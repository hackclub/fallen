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

    assert_enqueued_with(job: MfszRebuildJob) { patch faire_path, params: { entry: FILLED } }
    entry = users(:member).reload.faire_entry
    assert_equal [ "Glowpad", [ "RP2040", "KiCad" ], [ { "name" => "Mira", "country" => "SG" } ] ], [ entry.title_en, entry.built_with, entry.makers ]
    assert_not entry.published?

    patch faire_path, params: { entry: { photos: [ upload(users(:member)).signed_id ] } }
    assert entry.reload.published?
    assert_equal [ entry.public_id ], feed.map { it["id"] }
  end

  test "a photo someone else uploaded is refused" do
    sign_in_as users(:member)
    patch faire_path, params: { entry: FILLED.merge(photos: [ upload(users(:admin)).signed_id ]) }
    assert_not users(:member).reload.faire_entry&.photos&.attached?
  end

  test "translate saves, then a job fills the other language" do
    sign_in_as users(:member)
    assert_enqueued_with(job: FaireTranslationJob) do
      post faire_translate_path, params: { from: "en", entry: FILLED.merge(title_zh: "", tagline_zh: "", story_zh: "") }
    end
    entry = users(:member).reload.faire_entry
    assert_equal [ "pending", "" ], [ entry.translation_state, entry.title_zh ]

    with_model({ "title" => "发光小键盘", "tagline" => "会发光。", "story" => "我做的。" }) { FaireTranslationJob.perform_now(entry, "en") }
    assert_equal [ nil, "发光小键盘", "会发光。", "Glowpad" ], entry.reload.values_at(:translation_state, :title_zh, :tagline_zh, :title_en)

    with_model(OpenRouter::Error.new("down")) { FaireTranslationJob.perform_now(entry, "zh") }
    assert_equal "failed", entry.reload.translation_state
  end

  test "mfsz asks whether the visitor is signed in, from its own origin" do
    get faire_me_path
    assert_equal false, response.parsed_body["signed_in"]
    assert_equal "https://mfsz.hackclub.com", response.headers["Access-Control-Allow-Origin"]

    sign_in_as users(:member)
    get faire_me_path
    assert_equal [ true, false ], response.parsed_body.values_at("signed_in", "has_entry")
    assert_equal "true", response.headers["Access-Control-Allow-Credentials"]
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

  def upload(user)
    ActiveStorage::Blob.create_and_upload!(io: StringIO.new("png"), filename: "glowpad.png", content_type: "image/png", metadata: { Journal::UPLOADER_KEY => user.id })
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
