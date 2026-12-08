# frozen_string_literal: true

# /admin/shop/orders: staff send orders, cancel or drop them, and answer cancellation requests. Sending an order's HCB
# card grant (ShopGrant) moves money, so only admins can, as on /admin/grants.
class Admin::ShopOrderPolicy < ApplicationPolicy
  def index? = staff?
  def show? = staff?
  def update? = staff?
  def mark_sent? = staff? && record.pending?
  def reopen? = staff? && record.sent? && !granted?
  def cancel? = staff? && (record.pending? || record.sent?) && !granted?
  def drop? = staff? && record.pending? && record.event? && !granted?
  def decline_cancel? = staff? && record.cancel_requested?
  def address? = staff? && (record.pending? || record.sent?) && record.shop_item.ships?
  def drop_unqualified? = staff? && Time.current > DailyGoal::DEADLINE
  def send_grant? = admin? && record.pending? && record.shop_item.grant? && record.shop_grant&.status.in?(%w[pending failed]) && HcbConnection.current&.connected? && Hcb.configured?

  private

  def granted? = (record.shop_item.grant? && record.shop_grant&.holds_order?) || false

  class Scope < ApplicationPolicy::Scope
    def resolve = user&.staff? ? scope.all : scope.none
  end
end
