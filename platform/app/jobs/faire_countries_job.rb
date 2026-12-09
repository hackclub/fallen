# The map on mfsz.hackclub.com: where everyone who qualified for the trip comes from, not only those who've written
# an entry yet. Fills in User#country from Hack Club Auth for qualified people who haven't signed in since it was kept
# (sign-in keeps it, User#assign_from_hca), then counts qualified people per country into the cache that
# Api::FaireController#entries serves, so mfsz asking every minute doesn't rerun TicketStandings each time.
class FaireCountriesJob < ApplicationJob
  queue_as :background
  limits_concurrency key: "faire_countries", duration: 30.minutes, on_conflict: :discard

  CACHE_KEY = "faire:countries"

  def self.counts = Rails.cache.read(CACHE_KEY) || {}

  def perform
    qualified = TicketStandings.people.where(standing: "qualified")
    qualified.where(country: nil).where.not(hca_token: nil).each do |user|
      code = User.country_from(HCA.identity(user.hca_token))
      User.where(id: user.id).update_all(country: code) if code
    rescue Faraday::Error
      next
    end
    counts = User.where(id: qualified.pluck(:id)).where.not(country: nil).group(:country).count
    Rails.cache.write(CACHE_KEY, counts.sort.to_h, expires_in: 1.week)
  end
end
