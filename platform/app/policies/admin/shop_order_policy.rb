# frozen_string_literal: true

# /admin/shop/orders: staff send orders, cancel or drop them, and answer cancellation requests.
class Admin::ShopOrderPolicy < ApplicationPolicy
  def index? = staff?
  def show? = staff?
  def update? = staff?
  def mark_sent? = staff? && record.pending?
  def reopen? = staff? && record.sent?
  def cancel? = staff? && (record.pending? || record.sent?)
  def drop? = staff? && record.pending? && record.event?
  def decline_cancel? = staff? && record.cancel_requested?
  def address? = staff? && (record.pending? || record.sent?) && record.shop_item.ships?
  def drop_unqualified? = staff? && Time.current > DailyGoal::DEADLINE

  class Scope < ApplicationPolicy::Scope
    def resolve = user&.staff? ? scope.all : scope.none
  end
end
