require "test_helper"

class AuthTest < ActionDispatch::IntegrationTest
  test "sign in start falls back to the dev login when HCA is not configured" do
    get sign_in_path
    assert_redirected_to dev_path
  end

  test "sign in start redirects to HCA with a state stored in a cookie" do
    with_env("HCA_CLIENT_ID" => "id", "HCA_CLIENT_SECRET" => "secret") do
      get sign_in_path
      assert_response :redirect
      assert_match %r{\Ahttps://hca\.dinosaurbbq\.org/oauth/authorize\?}, response.location
      state = Rack::Utils.parse_query(URI(response.location).query)["state"]
      assert_equal 48, state.length
      assert cookies[:oauth_state].present?
    end
  end

  test "sign in start passes the email to fill in on to HCA" do
    with_env("HCA_CLIENT_ID" => "id", "HCA_CLIENT_SECRET" => "secret") do
      get sign_in_path(login_hint: "someone@example.com")
      assert_equal "someone@example.com", Rack::Utils.parse_query(URI(response.location).query)["login_hint"]
    end
  end

  test "sharing an address asks HCA for it and comes back to the submit popup; with none on file, HCA's page to add one" do
    with_env("HCA_CLIENT_ID" => "id", "HCA_CLIENT_SECRET" => "secret") do
      sign_in_as users(:member)
      get sign_in_path(address: 1, return_to: "/projects/prj_x#submit")
      query = Rack::Utils.parse_query(URI(response.location).query)
      assert_includes query["scope"].split, "address"

      identity = { "id" => users(:member).hca_id, "primary_email" => users(:member).email, "addresses" => [] }
      stub_method(HCA, :exchange_code_for_token, { "access_token" => "tok", "scope" => query["scope"] }) do
        stub_method(HCA, :identity, identity) { get hca_callback_path(code: "abc", state: query["state"]) }
      end
      assert_equal "https://hca.dinosaurbbq.org/portal/address?#{{ return_to: "http://www.example.com/projects/prj_x#submit" }.to_query}", response.location
      assert users(:member).reload.hca_address_shared?
    end
  end

  test "someone approved without an address is asked for it once at sign-in, and sharing it sends their YSWS row again" do
    with_env("HCA_CLIENT_ID" => "id", "HCA_CLIENT_SECRET" => "secret") do
      member = users(:member)
      submission = submit_design(projects(:station))
      submission.update!(status: "approved", ysws_airtable_ids: { member.id.to_s => "recX" })

      sign_in_through_hca(member.hca_id)
      assert_redirected_to sign_in_path(address: 1, return_to: home_path)

      get response.location
      query = Rack::Utils.parse_query(URI(response.location).query)
      assert_includes query["scope"].split, "address"

      identity = { "id" => member.hca_id, "primary_email" => member.email, "addresses" => [ { "line_1" => "1 Main St" } ] }
      assert_enqueued_with(job: YswsSubmissionJob, args: [ submission ]) do
        stub_method(HCA, :exchange_code_for_token, { "access_token" => "tok", "scope" => query["scope"] }) do
          stub_method(HCA, :identity, identity) { get hca_callback_path(code: "abc", state: query["state"]) }
        end
      end
      assert_redirected_to home_path
      assert member.reload.hca_address_shared?
    end
  end

  test "an address request that comes back without one still signs in, instead of asking again" do
    with_env("HCA_CLIENT_ID" => "id", "HCA_CLIENT_SECRET" => "secret") do
      submit_design(projects(:station)).update!(status: "approved")
      get sign_in_path(address: 1)
      state = Rack::Utils.parse_query(URI(response.location).query)["state"]
      sign_in_through_hca(users(:member).hca_id, state:)
      assert_redirected_to home_path
    end
  end

  test "a session from before someone owed an address is sent to share it once, and turning it down leaves them where they were" do
    with_env("HCA_CLIENT_ID" => "id", "HCA_CLIENT_SECRET" => "secret") do
      sign_in_through_hca(users(:member).hca_id)
      assert_redirected_to home_path
      submit_design(projects(:station))
      get home_path
      assert_response :success, "this session already checked"

      reset!
      sign_in_as(users(:member))
      get home_path, headers: { "X-Inertia" => "true", "Purpose" => "prefetch" }
      assert_response :conflict, "a hover prefetch gets the ask too, and Inertia drops it"
      get project_path(projects(:station))
      assert_redirected_to sign_in_path(address: 1, return_to: project_path(projects(:station)))

      get response.location
      state = Rack::Utils.parse_query(URI(response.location).query)["state"]
      get hca_callback_path(error: "access_denied", state:)
      assert_redirected_to project_path(projects(:station))
      get project_path(projects(:station))
      assert_response :success
    end
  end

  test "no address is asked for at sign-in without an approved design" do
    with_env("HCA_CLIENT_ID" => "id", "HCA_CLIENT_SECRET" => "secret") do
      sign_in_through_hca(users(:member).hca_id)
      assert_redirected_to home_path
    end
  end

  test "callback rejects a state mismatch" do
    get hca_callback_path(code: "abc", state: "nope")
    assert_redirected_to root_path
    assert_match(/state mismatch/, flash[:alert])
  end

  test "callback creates the user, signs them in and returns to the requested page" do
    with_env("HCA_CLIENT_ID" => "id", "HCA_CLIENT_SECRET" => "secret") do
      get home_path
      assert_redirected_to root_path

      get sign_in_path
      state = Rack::Utils.parse_query(URI(response.location).query)["state"]

      identity = { "id" => "hca_new", "primary_email" => "new@example.com", "first_name" => "New", "last_name" => "Person", "slack_id" => "U0NEW" }
      stub_method(HCA, :exchange_code_for_token, { "access_token" => "tok" }) do
        stub_method(HCA, :identity, identity) do
          assert_difference("User.count", 1) do
            assert_enqueued_with(job: SyncSlackProfileJob) do
              get hca_callback_path(code: "abc", state: state)
            end
          end
        end
      end

      assert_redirected_to home_path
      user = User.find_by!(hca_id: "hca_new")
      assert_equal user.id, session[:user_id]
      assert_equal "New Person", user.display_name

      get hca_callback_path(code: "abc", state: state)
      assert_match(/state mismatch/, flash[:alert], "states are single use")
    end
  end

  test "a new account keeps the UTM tags and referrer of its first visit" do
    with_env("HCA_CLIENT_ID" => "id", "HCA_CLIENT_SECRET" => "secret") do
      get root_path(utm_source: "reddit", utm_campaign: "launch", ref: "ysws", junk: "x"), headers: { "Referer" => "https://www.reddit.com/r/hackclub/comments/abc?share=me" }
      get root_path(utm_source: "later")

      sign_in_through_hca("hca_tagged")

      source = User.find_by!(hca_id: "hca_tagged").signup_source
      assert_equal "reddit", source["utm_source"]
      assert_equal "launch", source["utm_campaign"]
      assert_equal "ysws", source["ref"]
      assert_equal "https://www.reddit.com/r/hackclub/comments/abc", source["referrer"]
      assert_equal "/", source["landing_path"]
      assert_not source.key?("junk")
      assert cookies[:signup_source].blank?
    end
  end

  test "signing in to an existing account leaves its signup source alone" do
    with_env("HCA_CLIENT_ID" => "id", "HCA_CLIENT_SECRET" => "secret") do
      member = users(:member)
      get root_path(utm_source: "newsletter")
      sign_in_through_hca(member.hca_id)

      assert_equal({}, member.reload.signup_source)
    end
  end

  test "a callback loaded twice signs the second one in as whoever the first was, without redeeming the code again" do
    cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    with_env("HCA_CLIENT_ID" => "id", "HCA_CLIENT_SECRET" => "secret") do
      get sign_in_path
      state = Rack::Utils.parse_query(URI(response.location).query)["state"]
      duplicate = open_session
      duplicate.cookies[:oauth_state] = cookies[:oauth_state]

      sign_in_through_hca(users(:member).hca_id, state: state)
      stub_method(HCA, :exchange_code_for_token, nil) { duplicate.get hca_callback_path(code: "abc", state: state) }

      duplicate.assert_redirected_to home_path
      assert_equal users(:member).id, duplicate.session[:user_id]
    end
  ensure
    Rails.cache = cache
  end

  test "a code someone else just used doesn't sign in a browser with its own state" do
    cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    with_env("HCA_CLIENT_ID" => "id", "HCA_CLIENT_SECRET" => "secret") do
      sign_in_through_hca(users(:member).hca_id)

      attacker = open_session
      attacker.get sign_in_path
      their_state = Rack::Utils.parse_query(URI(attacker.response.location).query)["state"]
      stub_method(HCA, :exchange_code_for_token, nil) { attacker.get hca_callback_path(code: "abc", state: their_state) }

      assert_nil attacker.session[:user_id]
      attacker.assert_redirected_to root_path
    end
  ensure
    Rails.cache = cache
  end

  test "two sign-ins at once for a new person end up in the same account" do
    original = User.method(:joined_from_slack)
    # The other tab saves the account between this one looking for it and saving its own.
    User.define_singleton_method(:joined_from_slack) do |slack_id|
      User.create!(hca_id: "hca_race", email: "race@example.com", display_name: "Racer", roles: [ "user" ]) unless User.exists?(hca_id: "hca_race")
      original.call(slack_id)
    end
    with_env("HCA_CLIENT_ID" => "id", "HCA_CLIENT_SECRET" => "secret") do
      assert_difference -> { User.count }, 1 do
        sign_in_through_hca("hca_race")
      end
    end
    assert_nil flash[:alert]
    assert_equal User.find_by(hca_id: "hca_race").id, session[:user_id]
  ensure
    User.define_singleton_method(:joined_from_slack, original)
  end

  test "visits without tags or another site's referrer remember nothing" do
    get root_path, headers: { "Referer" => "http://www.example.com/somewhere" }
    assert cookies[:signup_source].blank?
  end

  test "sign out clears the session" do
    sign_in_as users(:member)
    delete sign_out_path
    assert_redirected_to root_path
    get home_path
    assert_redirected_to root_path
  end

  private

  def sign_in_through_hca(hca_id, state: nil)
    state ||= begin
      get sign_in_path
      Rack::Utils.parse_query(URI(response.location).query)["state"]
    end
    stub_method(HCA, :exchange_code_for_token, { "access_token" => "tok" }) do
      stub_method(HCA, :identity, { "id" => hca_id, "primary_email" => "#{hca_id}@example.com" }) do
        get hca_callback_path(code: "abc", state: state)
      end
    end
  end
end
