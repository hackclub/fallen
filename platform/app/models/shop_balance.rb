# frozen_string_literal: true

# What someone can spend in the shop. All XP counts toward qualifying and spending never takes it away; every XP past
# QUALIFYING_XP is $1 of balance. Orders (ShopOrder.counted) and design funding approved after they reached it
# (GrantPayout) come out of the balance, so an 80 XP hotel night bought at 600 XP means the balance starts at 1080.
#
# Only event items may take it below zero, and only for people with more than EVENT_MIN_APPROVED_XP approved XP (XP
# from journals an approved design or build covered, after any cut) who say they've booked their flight or are confident they'll come.
class ShopBalance
  QUALIFYING_XP = Evolution::STAGE_XP.last
  EVENT_MIN_APPROVED_XP = 300

  attr_reader :user

  def initialize(user)
    @user = user
  end

  def xp = user.xp
  def to_go = [ QUALIFYING_XP - xp, 0 ].max
  def balance = xp - QUALIFYING_XP - spent - funding
  def spent = @spent ||= user.shop_orders.counted.sum(:total)

  # Funding is in dollars and XP past qualifying is $1 each, so a part of a dollar counts as a whole one.
  def funding
    @funding ||= reached_at ? GrantPayout.where(user:, created_at: reached_at..).sum(:amount_cents).fdiv(100).ceil : 0
  end

  # When their XP first reached QUALIFYING_XP, replaying their ledger in order; nil if it hasn't.
  def reached_at
    return @reached_at if defined?(@reached_at)
    return @reached_at = nil if xp < QUALIFYING_XP

    @reached_at = XpEntry.connection.select_value(XpEntry.sanitize_sql_array([ <<~SQL.squish, user.id, QUALIFYING_XP ]))
      SELECT created_at FROM (
        SELECT created_at, SUM(amount) OVER (ORDER BY created_at, id) AS total
        FROM xp_entries WHERE user_id = ? AND discarded_at IS NULL
      ) running WHERE total >= ? ORDER BY created_at LIMIT 1
    SQL
  end

  def approved_xp
    @approved_xp ||= XpEntry.kept.where(user:, kind: "journal", source_type: "Journal")
      .joins("JOIN journals ON journals.id = xp_entries.source_id AND journals.discarded_at IS NULL")
      .where(<<~SQL.squish).sum(:amount)
        journals.created_at <= (
          SELECT MAX(COALESCE(submissions.journals_until, submissions.created_at)) FROM submissions
          WHERE submissions.project_id = journals.project_id AND submissions.status = 'approved'
        )
      SQL
  end

  def event_unlocked? = approved_xp > EVENT_MIN_APPROVED_XP

  # Why they can't buy `quantity` of `item` now, in words for the button, or nil if they can. Stock and the
  # per-person limit are ShopOrder.place!'s.
  def refusal(item, quantity = 1, flights: false)
    cost = item.price * quantity
    if item.event?
      return "Needs #{EVENT_MIN_APPROVED_XP - approved_xp + 1} more approved XP" unless event_unlocked?
      return "Tick that you're coming to the event" unless flights
    elsif balance < cost
      return "You need #{cost - balance} more XP"
    end
    nil
  end
end
