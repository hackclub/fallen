# Who qualifies for a ticket under TicketLine (TicketStandings): qualified, qualifying once their waiting XP is
# approved, and close, with what they've claimed. Ticket claims themselves are approved at /admin/ticket-claims.
class Admin::TicketsController < Admin::ApplicationController
  skip_after_action :verify_policy_scoped # No index action (Rails raises on `only: :index` otherwise)
  skip_after_action :verify_authorized # Same reason; #show authorizes explicitly

  def show
    authorize [ :admin, :qualifying ]
    tab = TicketStandings::TABS.include?(params[:tab]) ? params[:tab] : TicketStandings::TABS.first
    people = TicketStandings.people

    render inertia: "Admin/Tickets/Show", props: {
      tab:,
      start_xp: Evolution::ON_TRACK_XP,
      floor_xp: TicketLine::FLOOR,
      finish_xp: ShopBalance::QUALIFYING_XP,
      close_xp: TicketStandings::CLOSE_XP,
      deadline: DailyGoal::DEADLINE.iso8601,
      summary: -> { TicketStandings.summary(people) },
      **paged_table(TicketStandings.tab(people, tab), AdminTicketStandingSerializer, :rows)
    }
  end
end
