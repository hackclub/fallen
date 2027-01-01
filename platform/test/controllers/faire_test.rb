require "test_helper"

class FaireTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  FILLED = {
    category: "keyboard", title_en: "Glowpad", title_zh: "发光小键盘", tagline_en: "Nine keys that glow.", tagline_zh: "会发光的九键键盘。",
    story_en: "I built it.\n\nIt glows.", story_zh: "我做的。\n\n它会发光。", link: "https://github.com/example/glowpad",
    makers: [ { name: "Mira", country: "sg" } ], built_with: [ "RP2040", " KiCad ", "" ]
  }.freeze

  setup { TicketGrant.create!(user: users(:member), memo: "Qualified") }

  test "someone signed out is sent to Hack Club Auth and comes back" do
    get faire_entries_path
    assert_redirected_to sign_in_path
  end

  test "someone who hasn't qualified sees why" do
    sign_in_as users(:newcomer)
    props = inertia_props(faire_entries_path, "FaireEntries/Index")
    assert_equal [ false, [], false ], props.values_at("maker", "entries", "can_add")

    post faire_entries_path
    assert_empty users(:newcomer).reload.faire_entries
  end

  test "a qualified maker writes their entry, and it goes live once it has a photo" do
    sign_in_as users(:member)
    assert inertia_props(faire_entries_path, "FaireEntries/Index")["can_add"]
    entry = add_entry

    patch faire_entry_path(entry.public_id), params: { entry: FILLED }
    entry.reload
    assert_equal [ "Glowpad", [ "RP2040", "KiCad" ], [ { "name" => "Mira", "country" => "SG" } ] ], [ entry.title_en, entry.built_with, entry.makers ]
    assert_not entry.published?

    patch faire_entry_path(entry.public_id), params: { entry: { photos: [ upload(users(:member)).signed_id ] } }
    assert entry.reload.published?
    assert_equal [ entry.public_id ], feed.map { it["id"] }
  end

  test "a demo video is an MP4 they uploaded, kept across saves and taken off with a blank" do
    sign_in_as users(:member)
    photo = upload(users(:member))
    video = upload(users(:member), "video/mp4")
    entry = add_entry
    patch faire_entry_path(entry.public_id), params: { entry: FILLED.merge(photos: [ photo.signed_id ], video: video.signed_id) }
    entry.reload
    assert_equal video, entry.video.blob

    patch faire_entry_path(entry.public_id), params: { entry: FILLED.merge(photos: [ photo.signed_id ], video: video.signed_id, title_en: "Glowpad 2") }
    assert_equal [ "Glowpad 2", video, [ photo ] ], [ entry.reload.title_en, entry.video.blob, entry.photos.blobs.to_a ]
    assert ActiveStorage::Blob.exists?(video.id)
    assert_equal video.checksum, feed.first.dig("video", "checksum")
    assert_equal [ photo.checksum ], feed.first["photos"].map { it["checksum"] }

    patch faire_entry_path(entry.public_id), params: { entry: { video: upload(users(:member)).signed_id } }
    assert_equal video, entry.reload.video.blob, "a picture isn't a video"

    patch faire_entry_path(entry.public_id), params: { entry: { video: "" } }
    assert_not entry.reload.video.attached?
  end

  test "photos keep the order they were put in, the cover first" do
    sign_in_as users(:member)
    first, second = upload(users(:member)), upload(users(:member))
    entry = add_entry
    patch faire_entry_path(entry.public_id), params: { entry: FILLED.merge(photos: [ first.signed_id, second.signed_id ]) }
    patch faire_entry_path(entry.public_id), params: { entry: { photos: [ second.signed_id, first.signed_id ] } }

    assert_equal [ second.signed_id, first.signed_id ], inertia_props(faire_entry_path(entry.public_id), "FaireEntries/Show").dig("entry", "photos").map { it["id"] }
    assert_equal 2, entry.photos.count, "reordering keeps both photos"
  end

  test "it isn't on the site without a link to the source" do
    sign_in_as users(:member)
    entry = add_entry
    patch faire_entry_path(entry.public_id), params: { entry: FILLED.merge(link: "", photos: [ upload(users(:member)).signed_id ]) }
    assert_not entry.reload.published?
    assert_empty feed
  end

  test "only someone who may write an entry can upload a video" do
    video = { filename: "demo.mp4", byte_size: 1000, checksum: Digest::MD5.base64digest("x"), content_type: "video/mp4" }
    sign_in_as users(:newcomer)
    post uploads_path, params: { blob: video }, as: :json
    assert_response :unprocessable_content

    sign_in_as users(:member)
    post uploads_path, params: { blob: video }, as: :json
    assert_response :success
  end

  test "a photo someone else uploaded is refused" do
    sign_in_as users(:member)
    entry = add_entry
    patch faire_entry_path(entry.public_id), params: { entry: FILLED.merge(photos: [ upload(users(:admin)).signed_id ]) }
    assert_not entry.reload.photos.attached?
  end

  test "translate saves, then a job fills the other language" do
    sign_in_as users(:member)
    entry = add_entry
    assert_enqueued_with(job: FaireTranslationJob) do
      post translate_faire_entry_path(entry.public_id), params: { from: "en", entry: FILLED.merge(title_zh: "", tagline_zh: "", story_zh: "") }, as: :json
    end
    assert_response :accepted
    entry.reload
    assert_equal [ "pending", "" ], [ entry.translation_state, entry.title_zh ]
    get translation_faire_entry_path(entry.public_id)
    assert_equal "pending", response.parsed_body["state"]

    with_model({ "title" => "发光小键盘", "tagline" => "会发光。", "story" => "我做的。" }) { FaireTranslationJob.perform_now(entry, "en") }
    assert_equal [ nil, "发光小键盘", "会发光。", "Glowpad" ], entry.reload.values_at(:translation_state, :title_zh, :tagline_zh, :title_en)
    get translation_faire_entry_path(entry.public_id)
    assert_equal [ "done", "发光小键盘" ], response.parsed_body.values_at("state", "title_zh")

    entry.update!(translation_state: "pending")
    with_model(OpenRouter::Error.new("down")) { FaireTranslationJob.perform_now(entry, "zh") }
    assert_equal "failed", entry.reload.translation_state

    entry.update!(translation_state: "pending")
    with_model({ "title" => "x" * 500, "tagline" => "y", "story" => "z" }) { FaireTranslationJob.perform_now(entry, "zh") }
    assert_equal [ nil, 80 ], [ entry.reload.translation_state, entry.title_en.length ], "a long answer is cut to fit, never stuck"

    entry.update!(translation_state: "pending")
    with_model({ "title" => "only a title" }) { FaireTranslationJob.perform_now(entry, "zh") }
    assert_equal "failed", entry.reload.translation_state
  end

  test "someone showing several projects writes each one, up to the limit, and can delete one" do
    sign_in_as users(:member)
    entries = Array.new(FaireEntry::MAX_PER_PERSON) { add_entry }
    assert_equal entries.map(&:public_id), inertia_props(faire_entries_path, "FaireEntries/Index")["entries"].map { it["id"] }
    assert_not inertia_props(faire_entries_path, "FaireEntries/Index")["can_add"]
    assert_no_difference(-> { FaireEntry.count }) { post faire_entries_path }

    delete faire_entry_path(entries.first.public_id)
    assert_redirected_to faire_entries_path
    assert_equal FaireEntry::MAX_PER_PERSON - 1, users(:member).faire_entries.count
  end

  test "nobody sees or changes someone else's project" do
    theirs = complete_entry(users(:member))
    TicketGrant.create!(user: users(:newcomer), memo: "Qualified")
    sign_in_as users(:newcomer)
    patch faire_entry_path(theirs.public_id), params: { entry: { title_en: "Mine now" } }
    delete faire_entry_path(theirs.public_id)
    assert_equal "Glowpad", theirs.reload.title_en
    assert_empty inertia_props(faire_entries_path, "FaireEntries/Index")["entries"]
  end

  test "staff edit anyone's project, with photos they uploaded, but only the maker deletes it" do
    theirs = complete_entry(users(:member))
    sign_in_as users(:admin)
    assert_not inertia_props(faire_entry_path(theirs.public_id), "FaireEntries/Show")["mine"]
    photo = upload(users(:admin))
    patch faire_entry_path(theirs.public_id), params: { entry: { title_en: "Glowpad Pro", photos: [ *theirs.photos.blobs.map(&:signed_id), photo.signed_id ] } }
    assert_equal [ "Glowpad Pro", 2 ], [ theirs.reload.title_en, theirs.photos.count ]

    delete faire_entry_path(theirs.public_id)
    assert FaireEntry.exists?(theirs.id)
    assert_empty inertia_props(faire_entries_path, "FaireEntries/Index")["entries"], "their own list is still only theirs"
  end

  test "staff show an unfinished entry anyway, once the site has what it can't do without" do
    entry = complete_entry(users(:member))
    entry.update!(link: nil, tagline_zh: "", story_zh: "", makers: [ { "name" => "Mira", "country" => "" } ])
    assert_empty feed

    sign_in_as users(:admin)
    patch admin_faire_entry_path(entry.public_id), params: { entry: { forced: true } }
    assert entry.reload.forced_at
    assert_empty feed, "a maker without a country still keeps it off"

    entry.update!(makers: [ { "name" => "Mira", "country" => "SG" } ])
    assert_equal [ { "en" => "Nine keys that glow.", "zh" => "Nine keys that glow." }, nil ], feed.first.values_at("tagline", "link")

    patch admin_faire_entry_path(entry.public_id), params: { entry: { hidden: true } }
    assert_empty feed, "hidden wins"
    patch admin_faire_entry_path(entry.public_id), params: { entry: { hidden: false, forced: false } }
    assert_empty feed
  end

  test "the feed numbers entries oldest first, whatever their booths, for the printed /1 to /50 QR codes" do
    first, second = complete_entry(users(:member)), complete_entry(users(:member))
    second.update!(booth: "1")
    first.update!(booth: "2")
    assert_equal [ [ second.public_id, 2 ], [ first.public_id, 1 ] ], feed.map { it.values_at("id", "number") }
  end

  test "a link has to be a real web address" do
    sign_in_as users(:member)
    entry = add_entry
    [ "https://a:b", "https://%zz", "javascript:alert(1)", "https://user:pw@example.com", "https://localhost" ].each do |link|
      patch faire_entry_path(entry.public_id), params: { entry: { link: } }
      assert_nil entry.reload.link, link
    end
    patch faire_entry_path(entry.public_id), params: { entry: { link: "https://github.com/a/b" } }
    assert_equal "https://github.com/a/b", entry.reload.link
  end

  test "a banned maker's project leaves the public site, and someone who stopped qualifying can still delete theirs" do
    entry = complete_entry(users(:member))
    assert_equal [ entry.public_id ], feed.map { it["id"] }
    users(:member).update_columns(is_banned: true)
    assert_empty feed

    users(:member).update_columns(is_banned: false)
    TicketGrant.where(user: users(:member)).delete_all
    sign_in_as users(:member)
    delete faire_entry_path(entry.public_id)
    assert_not FaireEntry.exists?(entry.id)
  end

  test "without a ticket, someone keeps the entries they have, to edit but not add to" do
    entry = complete_entry(users(:member))
    TicketGrant.where(user: users(:member)).delete_all
    sign_in_as users(:member)
    props = inertia_props(faire_entries_path, "FaireEntries/Index")
    assert_equal [ true, [ entry.public_id ], false ], [ props["maker"], props["entries"].pluck("id"), props["can_add"] ]

    get faire_entry_path(entry.public_id)
    assert_response :success
    patch faire_entry_path(entry.public_id), params: { entry: { title_en: "Still mine" } }
    assert_equal "Still mine", entry.reload.title_en
    post uploads_path, params: { blob: { filename: "demo.mp4", byte_size: 12, checksum: Digest::MD5.base64digest("x"), content_type: "video/mp4" } }, as: :json
    assert_response :success
    assert_no_difference(-> { FaireEntry.count }) { post faire_entries_path }

    sign_in_as users(:newcomer)
    patch faire_entry_path(entry.public_id), params: { entry: { title_en: "Not yours" } }
    assert_equal "Still mine", entry.reload.title_en
  end

  test "an MP4 called a PNG is still a video, so only makers get it through" do
    sign_in_as users(:newcomer)
    post uploads_path, params: { blob: { filename: "x.png", byte_size: 12, checksum: Digest::MD5.base64digest("x"), content_type: "image/png" } }, as: :json
    blob = ActiveStorage::Blob.find_signed(response.parsed_body["finish_url"][%r{/uploads/([^/?]+)}, 1], purpose: UploadsController::TOKEN_PURPOSE)
    blob.service.upload(blob.key, StringIO.new("\x00\x00\x00\x18ftypmp42\x00\x00\x00\x00mp42isom"))
    patch response.parsed_body["finish_url"], as: :json
    assert_response :unprocessable_content
  end

  test "staff set booths and hide entries; members can't" do
    entry = complete_entry(users(:member))
    sign_in_as users(:member)
    patch admin_faire_entry_path(entry.public_id), params: { entry: { booth: "2" } }
    assert_nil entry.reload.booth

    sign_in_as users(:admin)
    assert_equal [ entry.public_id ], inertia_props(admin_faire_entries_path, "Admin/FaireEntries/Index")["entries"].map { it["id"] }
    patch admin_faire_entry_path(entry.public_id), params: { entry: { booth: "b2" } }
    assert_equal "B2", entry.reload.booth
    assert_equal [ "B2" ], feed.map { it["booth"] }

    patch admin_faire_entry_path(entry.public_id), params: { entry: { hidden: true } }
    assert entry.reload.hidden_at
    assert_empty feed
  end

  private

  def upload(user, content_type = "image/png")
    ActiveStorage::Blob.create_and_upload!(io: StringIO.new("bytes"), filename: "glowpad", content_type:, metadata: { Journal::UPLOADER_KEY => user.id })
  end

  # Pressing "Add a project": a new, empty entry, opened in the editor.
  def add_entry
    post faire_entries_path
    FaireEntry.find_by_public_id!(response.location[%r{/faire/([^/?]+)}, 1])
  end

  def complete_entry(user)
    FaireEntry.start(user).tap { it.update!(**FILLED.except(:makers), makers: [ { "name" => "Mira", "country" => "SG" } ], photos: [ upload(user).signed_id ]) }
  end

  def feed
    get faire_entries_feed_path
    response.parsed_body["entries"]
  end

  def with_model(reply)
    original = OpenRouter.method(:json)
    OpenRouter.define_singleton_method(:json) { |**| reply.is_a?(Exception) ? raise(reply) : reply }
    yield
  ensure
    OpenRouter.define_singleton_method(:json, original)
  end
end
