require "test_helper"

class FaireCountriesJobTest < ActiveJob::TestCase
  test "the country is the main Hack Club Auth address's, when there is one" do
    identity = { "addresses" => [ { "country" => "ca" }, { "country" => "SG", "primary" => true } ] }
    assert_equal "SG", User.country_from(identity)
    assert_nil User.country_from({})
    assert_nil User.country_from({ "addresses" => [ { "country" => "Singapore" } ] })
  end

  test "counts where everyone who qualified comes from, asking Hack Club Auth for the ones it doesn't know" do
    TicketGrant.create!(user: users(:member), memo: "Qualified")
    TicketGrant.create!(user: users(:admin), memo: "Qualified")
    users(:member).update!(hca_token: "token")
    users(:admin).update!(country: "JP")
    users(:newcomer).update!(country: "US") # didn't qualify

    with_cache(ActiveSupport::Cache::MemoryStore.new) do
      with_identity({ "addresses" => [ { "country" => "SG", "primary" => true } ] }) { FaireCountriesJob.perform_now }
      assert_equal "SG", users(:member).reload.country
      assert_equal({ "JP" => 1, "SG" => 1 }, FaireCountriesJob.counts)
      assert_equal 2, FaireCountriesJob.people
    end
  end

  test "someone Hack Club Auth can't be reached for is left for next time" do
    TicketGrant.create!(user: users(:member), memo: "Qualified")
    users(:member).update!(hca_token: "token")
    with_cache(ActiveSupport::Cache::MemoryStore.new) do
      with_identity(Faraday::ConnectionFailed.new("down")) { FaireCountriesJob.perform_now }
      assert_nil users(:member).reload.country
      assert_equal({}, FaireCountriesJob.counts)
    end
  end

  private

  def with_identity(reply)
    original = HCA.method(:identity)
    HCA.define_singleton_method(:identity) { |_token| reply.is_a?(Exception) ? raise(reply) : reply }
    yield
  ensure
    HCA.define_singleton_method(:identity, original)
  end

  def with_cache(store)
    original = Rails.cache
    Rails.cache = store
    yield
  ensure
    Rails.cache = original
  end
end
