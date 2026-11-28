# frozen_string_literal: true

# /admin/reviewers: how many design reviews each reviewer has made. Design reviewers and admins.
class Admin::ReviewerStatsPolicy < ApplicationPolicy
  def show? = user&.reviews_designs? || false
end
