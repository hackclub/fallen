# Sends shop grants (ShopGrant) still waiting: ones HCB turned away (down, token expired), and ones made before
# automatic sending was on. Failed ones aren't touched: they may have reached HCB, so an admin settles them.
class ShopGrantSweepJob < ApplicationJob
  queue_as :background
  limits_concurrency key: "shop_grant_sweep", duration: 5.minutes, on_conflict: :discard

  def perform
    return unless ShopGrant.automatic?

    ShopGrant.where(status: "pending").find_each { ShopGrantJob.perform_later(it) }
  end
end
