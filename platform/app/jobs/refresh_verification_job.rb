# Someone's verification status otherwise changes only when they sign in, so a team waiting on them to verify asks
# Hack Club Auth again with the token they last signed in with (ProjectsController#verification_props). A token that
# no longer works leaves the status as it was; they'll be picked up when they next sign in.
class RefreshVerificationJob < ApplicationJob
  queue_as :default

  def perform(user)
    return if user.hca_token.blank?

    status = HCA.identity(user.hca_token)["verification_status"]
    user.update!(verification_status: status) if status.present? && status != user.verification_status
  rescue Faraday::Error
    nil
  end
end
