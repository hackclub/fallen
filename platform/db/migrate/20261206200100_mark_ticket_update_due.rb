# The home bar asked for approved XP from when ticket_line went on for everyone (02:47 UTC on Dec 6) until the rule
# changed to XP approved or not. Everyone on the site since then who's under the final stage's XP hears the change
# once from their pet. Anyone who only came after the fix hears it too: it reads as news either way.
class MarkTicketUpdateDue < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  # About a hundred rows of one table, by columns it already filters on: no lock worth worrying about.
  def up
    safety_assured do
      execute <<~SQL.squish
        UPDATE users SET ticket_update_due = true
        WHERE discarded_at IS NULL AND pet IS NOT NULL AND xp < 1000 AND last_seen_at >= '2026-12-06 02:47:43'
      SQL
    end
  end

  def down
    safety_assured { execute "UPDATE users SET ticket_update_due = false WHERE ticket_update_due" }
  end
end
