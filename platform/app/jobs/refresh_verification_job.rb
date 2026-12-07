# Someone's verification status otherwise changes only when they sign in, so whatever is waiting on them to verify
# (sending a design, claiming a ticket) asks Hack Club Auth again with the token they last signed in with. A token that
# no longer works leaves the status as it was; they'll be picked up when they next sign in, which the submit popup's
# "Check again" does for your own status.
class RefreshVerificationJob < ApplicationJob
  queue_as :default

  # How often one person's status may be asked for. The pages poll a couple of seconds after asking, so this is
  # short enough that coming back from verifying finds it within a minute.
  EVERY = 1.minute

  # Asks again unless it was asked within EVERY.
  def self.ask_for(user)
    perform_later(user) if Rails.cache.write("verification_refresh:#{user.id}", true, expires_in: EVERY, unless_exist: true)
  end

  def perform(user)
    return if user.hca_token.blank?

    status = HCA.identity(user.hca_token)["verification_status"]
    user.update!(verification_status: status) if status.present? && status != user.verification_status
  rescue Faraday::Error
    nil
  end
end
