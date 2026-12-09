# frozen_string_literal: true

# /admin/faire: staff see every Maker Faire entry, set its booth and hide one from the public site.
class Admin::FaireEntryPolicy < ApplicationPolicy
  def index? = admin?
  def update? = admin?

  class Scope < Scope
    def resolve = user&.admin? ? scope.all : scope.none
  end
end
