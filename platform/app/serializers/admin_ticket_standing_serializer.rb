# frozen_string_literal: true

# A row of /admin/tickets: a person with the columns TicketStandings.people adds.
class AdminTicketStandingSerializer < ApplicationSerializer
  typelize_from User
  typelize person: "{ id: string; name: string; avatar: string }", xp: :number, approved_xp: :number, waiting_xp: :number,
           ticket_line: :number, standing: "'qualified' | 'waiting' | 'not_submitted' | 'close' | 'below'",
           claim_status: "'pending' | 'approved' | 'rejected' | null", claim_owed_xp: "number | null", claim_build: "boolean | null",
           flight_answer: "'booked' | 'yes' | 'maybe' | 'no' | null", pending_submission: :boolean, grant_memo: "string | null"
  attribute(:person) { |user| { id: user.public_id, name: user.display_name, avatar: user.avatar_url } }
  attributes :xp
  attribute(:waiting_xp) { |user| user.xp - user[:approved_xp] }
  %i[approved_xp ticket_line standing claim_status claim_owed_xp claim_build flight_answer pending_submission grant_memo].each do |column|
    attribute(column) { |user| user[column] }
  end
end
