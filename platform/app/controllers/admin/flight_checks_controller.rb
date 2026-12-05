# Every answer to the flight check (FlightCheck): whether people's travel is booked or they're coming, with their XP
# and design when they answered, to follow up with those who aren't sure.
class Admin::FlightChecksController < Admin::ApplicationController
  def index
    authorize [ :admin, FlightCheckAnswer ]
    answers = policy_scope([ :admin, FlightCheckAnswer ])

    render inertia: "Admin/FlightChecks/Index", props: {
      answer:,
      counts: -> { answers.group(:answer).count },
      **paged_table((answer ? answers.where(answer:) : answers).newest_first.includes(:user), AdminFlightCheckAnswerSerializer, :answers)
    }
  end

  private

  def answer = FlightCheck::ANSWERS.include?(params[:answer]) ? params[:answer] : nil
end
