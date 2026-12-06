# Adds someone whose ticket claim was approved to Fallen's event on Attend, with their legal name from Hack Club Auth
# (their display name split in two when HCA can't be asked) and the email they signed in with. Attend failing is
# retried; the last error stays on the claim for /admin/ticket-claims, where approving again sends it again.
class AttendParticipantJob < ApplicationJob
  queue_as :default

  retry_on Attend::Error, wait: :polynomially_longer, attempts: 5 do |job, error|
    job.arguments.first.update!(attend_error: error.message.truncate(250))
  end

  def perform(claim)
    return unless claim.approved? && claim.attend_added_at.nil?
    return claim.update!(attend_error: "ATTEND_API_KEY isn't set") unless Attend.configured?

    user = claim.user
    first, last = name_of(user)
    begin
      Attend.add_participant(first_name: first, last_name: last, email: user.email)
    rescue Attend::Error => e
      claim.update!(attend_error: e.message.truncate(250))
      raise
    end
    claim.update!(attend_added_at: Time.current, attend_error: nil)
  end

  private

  def name_of(user)
    identity = user.hca_token.present? ? HCA.identity(user.hca_token) : {}
    first, last = identity.values_at("first_name", "last_name").map { it.to_s.strip.presence }
    return [ first, last.to_s ] if first

    given, family = user.display_name.to_s.strip.split(/\s+/, 2)
    [ given.to_s, family.to_s ]
  rescue Faraday::Error, JSON::ParserError
    given, family = user.display_name.to_s.strip.split(/\s+/, 2)
    [ given.to_s, family.to_s ]
  end
end
