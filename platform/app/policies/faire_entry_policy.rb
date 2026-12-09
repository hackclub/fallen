# frozen_string_literal: true

# /faire: someone who qualified for the trip writes their own Maker Faire entry; anyone else signed in sees why they
# can't yet. Staff may write one too, to help.
class FaireEntryPolicy < ApplicationPolicy
  def visit? = user.present?
  def show? = maker?
  def update? = maker? && (record.is_a?(Class) || owner?)
  def translate? = update?

  private

  def maker? = user.present? && (admin? || TicketLine.new(user).qualified?)
end
