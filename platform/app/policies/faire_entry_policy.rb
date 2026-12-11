# frozen_string_literal: true

# /faire: someone who qualified for the trip writes their own Maker Faire entries, one per project they're showing;
# anyone else signed in sees that it isn't open to them yet. Staff may write some too, and edit anyone's from
# /admin/faire to help, but only the maker deletes one.
class FaireEntryPolicy < ApplicationPolicy
  def visit? = user.present?
  def write? = maker?
  def create? = maker? && FaireEntry.where(user:).count < FaireEntry::MAX_PER_PERSON
  def show? = admin? || (maker? && owner?)
  def update? = show?
  # Their own page is theirs to take down, even if they no longer qualify.
  def destroy? = user.present? && owner?
  def translate? = show?

  class Scope < Scope
    def resolve = user ? scope.where(user:) : scope.none
  end

  private

  def maker? = user.present? && (admin? || TicketLine.new(user).qualified?)
end
