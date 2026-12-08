class ShopGrantJob < ApplicationJob
  queue_as :background
  # Shares GrantPayoutJob's key: both check the person's HCB total before sending, so they take turns.
  limits_concurrency key: ->(grant, **) { "grant_payout_#{grant.user_id}" }, group: "hcb_grants", duration: 5.minutes
  discard_on ActiveJob::DeserializationError

  # `by_hand`: staff pressed Send grant on the order, so it goes even with automatic sending off; a failed one is
  # checked against HCB first.
  def perform(grant, by_hand: false)
    grant.check_hcb! if by_hand && grant.failed?
    grant.send! if grant.pending? && (by_hand || ShopGrant.automatic?)
  end
end
