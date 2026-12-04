# frozen_string_literal: true

# /admin/shop: what the shop sells, for admins.
class Admin::ShopItemPolicy < ApplicationPolicy
  def index? = admin?
  def create? = admin?
  def update? = admin?
  def destroy? = admin? && record.kept?

  class Scope < ApplicationPolicy::Scope
    def resolve = user&.admin? ? scope.all : scope.none
  end
end
