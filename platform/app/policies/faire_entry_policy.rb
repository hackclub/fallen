# frozen_string_literal: true

# /faire: someone with a ticket to the trip (User.ticket_holders) writes their own Maker Faire entries, one per project
# they're showing. Someone who already has entries keeps them without a ticket, to edit or delete but not add to; anyone
# else signed in sees that it isn't open to them yet. Staff may write some too, and edit anyone's from
# /admin/faire to help, but only the maker deletes one.
class FaireEntryPolicy < ApplicationPolicy
  def visit? = user.present?
  def write? = maker? || (user.present? && FaireEntry.exists?(user:))
  def create? = maker? && FaireEntry.where(user:).count < FaireEntry::MAX_PER_PERSON
  def show? = admin? || (user.present? && owner?)
  def update? = show?
  def destroy? = user.present? && owner?
  def translate? = show?

  class Scope < Scope
    def resolve = user ? scope.where(user:) : scope.none
  end

  private

  def maker? = user.present? && (admin? || user.ticket_holder?)
end
