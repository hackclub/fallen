# frozen_string_literal: true

# A row of the "granted" tab on /admin/ticket-claims: who was let qualify, why, by whom, and whether they've claimed.
class AdminTicketGrantSerializer < ApplicationSerializer
  typelize_from TicketGrant
  typelize id: :string, person: "{ id: string; name: string; avatar: string }", granted_by: "string | null",
    claim: "'pending' | 'approved' | 'rejected' | null", xp_now: :number
  attributes :memo, :created_at
  attribute(:id) { |grant| grant.id.to_s }
  attribute(:granted_by) { |grant| grant.granted_by&.display_name }
  attribute(:claim) { |grant| grant.user.ticket_claim&.status }
  attribute(:xp_now) { |grant| grant.user.xp }
  one :user, key: :person, resource: PersonSerializer
end
