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
    get faire_path
    assert_redirected_to sign_in_path
  end

  test "someone who hasn't qualified sees why" do
    sign_in_as users(:newcomer)
    props = inertia_props(faire_path, "FaireEntries/Show")
    assert_equal [ false, nil ], props.values_at("maker", "entry")

    patch faire_path, params: { entry: FILLED }
    assert_nil users(:newcomer).reload.faire_entry
  end

  test "a qualified maker writes their entry, and it goes live once it has a photo" do
    sign_in_as users(:member)
    props = inertia_props(faire_path, "FaireEntries/Show")
    assert props["maker"]
    assert_nil props.dig("entry", "id")

    patch faire_path, params: { entry: FILLED }
    entry = users(:member).reload.faire_entry
    assert_equal [ "Glowpad", [ "RP2040", "KiCad" ], [ { "name" => "Mira", "country" => "SG" } ] ], [ entry.title_en, entry.built_with, entry.makers ]
    assert_not entry.published?

    patch faire_path, params: { entry: { photos: [ upload(users(:member)).signed_id ] } }
    assert entry.reload.published?
    assert_equal [ entry.public_id ], feed.map { it["id"] }
  end

  test "a demo video is an MP4 they uploaded, kept across saves and taken off with a blank" do
    sign_in_as users(:member)
    photo = upload(users(:member))
    video = upload(users(:member), "video/mp4")
    patch faire_path, params: { entry: FILLED.merge(photos: [ photo.signed_id ], video: video.signed_id) }
    entry = users(:member).reload.faire_entry
    assert_equal video, entry.video.blob

    patch faire_path, params: { entry: FILLED.merge(photos: [ photo.signed_id ], video: video.signed_id, title_en: "Glowpad 2") }
    assert_equal [ "Glowpad 2", video, [ photo ] ], [ entry.reload.title_en, entry.video.blob, entry.photos.blobs.to_a ]
    assert ActiveStorage::Blob.exists?(video.id)
    assert_equal video.checksum, feed.first.dig("video", "checksum")

    patch faire_path, params: { entry: { video: upload(users(:member)).signed_id } }
    assert_equal video, entry.reload.video.blob, "a picture isn't a video"

    patch faire_path, params: { entry: { video: "" } }
    assert_not entry.reload.video.attached?
  end

  test "photos keep the order they were put in, the cover first" do
    sign_in_as users(:member)
    first, second = upload(users(:member)), upload(users(:member))
    patch faire_path, params: { entry: FILLED.merge(photos: [ first.signed_id, second.signed_id ]) }
    patch faire_path, params: { entry: { photos: [ second.signed_id, first.signed_id ] } }

    assert_equal [ second.signed_id, first.signed_id ], inertia_props(faire_path, "FaireEntries/Show").dig("entry", "photos").map { it["id"] }
    assert_equal 2, users(:member).reload.faire_entry.photos.count, "reordering keeps both photos"
  end

  test "it isn't on the site without a link to the source" do
    sign_in_as users(:member)
    patch faire_path, params: { entry: FILLED.merge(link: "", photos: [ upload(users(:member)).signed_id ]) }
    assert_not users(:member).reload.faire_entry.published?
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
    patch faire_path, params: { entry: FILLED.merge(photos: [ upload(users(:admin)).signed_id ]) }
    assert_not users(:member).reload.faire_entry&.photos&.attached?
  end

  test "translate saves, then a job fills the other language" do
    sign_in_as users(:member)
    assert_enqueued_with(job: FaireTranslationJob) do
      post faire_translate_path, params: { from: "en", entry: FILLED.merge(title_zh: "", tagline_zh: "", story_zh: "") }, as: :json
    end
    assert_response :accepted
    entry = users(:member).reload.faire_entry
    assert_equal [ "pending", "" ], [ entry.translation_state, entry.title_zh ]
    get faire_translation_path
    assert_equal "pending", response.parsed_body["state"]

    with_model({ "title" => "发光小键盘", "tagline" => "会发光。", "story" => "我做的。" }) { FaireTranslationJob.perform_now(entry, "en") }
    assert_equal [ nil, "发光小键盘", "会发光。", "Glowpad" ], entry.reload.values_at(:translation_state, :title_zh, :tagline_zh, :title_en)
    get faire_translation_path
    assert_equal [ "done", "发光小键盘" ], response.parsed_body.values_at("state", "title_zh")

    with_model(OpenRouter::Error.new("down")) { FaireTranslationJob.perform_now(entry, "zh") }
    assert_equal "failed", entry.reload.translation_state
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

  def complete_entry(user)
    FaireEntry.for(user).tap { it.update!(**FILLED.except(:makers), makers: [ { "name" => "Mira", "country" => "SG" } ], photos: [ upload(user).signed_id ]) }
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
