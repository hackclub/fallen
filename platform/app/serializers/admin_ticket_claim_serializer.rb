# frozen_string_literal: true

# A row of /admin/ticket-claims: who claimed, what they had then, what they promised to make up, and their XP now.
class AdminTicketClaimSerializer < ApplicationSerializer
  typelize_from TicketClaim
  typelize id: :string, status: "'pending' | 'approved' | 'rejected'", person: "{ id: string; name: string; avatar: string }", xp_now: :number, auto_approved: :boolean
  attributes :status, :approved_xp, :line, :owed_xp, :promised_build, :signed_email, :created_at, :decided_at, :attend_added_at, :attend_error, :granted, :memo
  attribute(:id) { |claim| claim.public_id }
  attribute(:xp_now) { |claim| claim.user.xp }
  attribute(:auto_approved) { |claim| claim.auto_approved? }
  one :user, key: :person, resource: PersonSerializer
end
