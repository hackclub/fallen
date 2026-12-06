# frozen_string_literal: true

# One answer to the flight check (FlightCheck), kept for /admin/flight-checks with where the person stood when they
# gave it: their XP, their design and whether they bumped it.
# == Schema Information
#
# Table name: flight_check_answers
#
#  id         :bigint           not null, primary key
#  answer     :string           not null
#  bumped     :boolean          default(FALSE), not null
#  design     :string           not null
#  xp         :integer          not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  user_id    :bigint           not null
#
# Indexes
#
#  index_flight_check_answers_on_answer_and_created_at  (answer,created_at)
#  index_flight_check_answers_on_created_at             (created_at)
#  index_flight_check_answers_on_user_id                (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
class FlightCheckAnswer < ApplicationRecord
  has_paper_trail

  belongs_to :user

  validates :answer, inclusion: { in: FlightCheck::ANSWERS }
  validates :design, inclusion: { in: FlightCheck::DESIGNS }

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }
end
