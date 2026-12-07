class AddGrantToTicketClaims < ActiveRecord::Migration[8.1]
  def change
    add_column :ticket_claims, :granted, :boolean, default: false, null: false
    add_column :ticket_claims, :memo, :text
  end
end
