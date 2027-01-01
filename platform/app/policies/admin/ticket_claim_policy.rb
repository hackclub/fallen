# frozen_string_literal: true

# /admin/ticket-claims: admins approve and reject ticket claims.
class Admin::TicketClaimPolicy < ApplicationPolicy
  def index? = admin?
  def update? = admin?

  class Scope < ApplicationPolicy::Scope
    def resolve = user&.admin? ? scope.all : scope.none
  end
end
