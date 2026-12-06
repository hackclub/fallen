# frozen_string_literal: true

# A row of /admin/flight-checks: who answered, what, and where they stood then.
class AdminFlightCheckAnswerSerializer < ApplicationSerializer
  typelize_from FlightCheckAnswer
  typelize answer: "'booked' | 'yes' | 'maybe' | 'no'", design: "'approved' | 'waiting' | 'bumped' | 'returned' | 'rejected' | 'none'",
           person: "{ id: string; name: string; avatar: string }"
  attributes :answer, :xp, :design, :bumped, :created_at
  one :user, key: :person, resource: PersonSerializer
end
