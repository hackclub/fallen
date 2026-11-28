# frozen_string_literal: true

# /admin/reviewers: how many design reviews each reviewer has made. Admins only.
class Admin::ReviewerStatsPolicy < ApplicationPolicy
  def show? = admin?
end
