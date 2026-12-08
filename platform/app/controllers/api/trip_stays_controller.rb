# What the hotel confirmation letter script (a Google Apps Script behind the "Hotel Confirmation Documentation" Fillout
# form) needs before it sends someone a letter in a staff member's name: whether the email belongs to someone with an
# approved ticket, and which event-item options (the extra hotel nights) they've bought and not cancelled. The secret
# is TRIP_STAY_SECRET, sent as `Authorization: Bearer <secret>`. Answers only for the account's own email, so the script
# sends letters to that address and nowhere else.
module Api
  class TripStaysController < ActionController::API
    def show
      return render json: { ok: false, error: "unauthorized" }, status: :unauthorized unless authorized?

      user = User.kept.find_by(email: params[:email].to_s.strip.downcase)
      render json: {
        ok: true,
        ticket: user&.ticket_claim&.status == "approved",
        nights: user ? user.shop_orders.counted.joins(:shop_item).where(shop_items: { category: "event" }).pluck(:options).flatten.uniq : []
      }
    end

    private

    def authorized?
      secret = ENV["TRIP_STAY_SECRET"].to_s
      given = request.authorization.to_s[/\ABearer\s+(.+)\z/i, 1]
      secret.present? && ActiveSupport::SecurityUtils.secure_compare(given.to_s, secret)
    end
  end
end
