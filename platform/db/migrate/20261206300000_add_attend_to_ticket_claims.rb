class AddAttendToTicketClaims < ActiveRecord::Migration[8.1]
  def change
    add_column :ticket_claims, :attend_added_at, :datetime
    add_column :ticket_claims, :attend_error, :string
  end
end
