# Whether the pet still has to tell someone the ticket rule changed (TicketUpdatesController): XP counts toward
# qualifying before it's approved. Set by the next migration for the people who could have seen the old wording.
class AddTicketUpdateDueToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :ticket_update_due, :boolean, null: false, default: false
  end
end
