# frozen_string_literal: true

# /admin/flight-checks: admins read every flight check answer.
class Admin::FlightCheckAnswerPolicy < ApplicationPolicy
  def index? = admin?

  class Scope < ApplicationPolicy::Scope
    def resolve = user&.admin? ? scope.all : scope.none
  end
end
