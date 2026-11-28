# frozen_string_literal: true

# Admins and design reviewers, so nothing private (no email or HCA id). A reviewer on /admin/reviewers with their counts (ReviewerStats.reviewers): design decisions credited to
# them, all time and lately, when they last decided one, and how many of theirs are waiting for a sign-off.
class AdminReviewerSerializer < ApplicationSerializer
  typelize_from User
  typelize id: :string, name: :string, avatar: :string, reviews: "{ all: number; lately: number; last_at: string | null }", awaiting_sign_off: :number

  attribute(:id) { |user| user.public_id }
  attribute(:name, &:display_name)
  attribute(:avatar, &:avatar_url)
  attribute(:reviews) { |user| params[:reviews].fetch(user.id) { { "all" => 0, "lately" => 0, "last_at" => nil } } }
  attribute(:awaiting_sign_off) { |user| params[:waiting].fetch(user.id, 0) }
end
