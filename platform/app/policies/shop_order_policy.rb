# frozen_string_literal: true

# The shop for participants: anyone signed in with Hack Club Auth can buy (ShopBalance decides what), and they see
# and ask to cancel only their own orders.
class ShopOrderPolicy < ApplicationPolicy
  def index? = buyer?
  def create? = buyer?
  def cancel? = buyer? && owner? && record.pending? && !record.cancel_requested?

  class Scope < ApplicationPolicy::Scope
    def resolve = user ? scope.where(user:) : scope.none
  end

  private

  def buyer? = user.present? && !user.trial? && !user.is_banned?
end
