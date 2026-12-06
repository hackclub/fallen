# Claiming a ticket to the trip (TicketClaim): one per person, what they had when they claimed, the promise they signed
# with their email when they claimed short of the final stage's XP or without an approved build, and the staff call on it.
class CreateTicketClaims < ActiveRecord::Migration[8.1]
  def change
    create_table :ticket_claims do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.string :status, null: false, default: "pending"
      t.integer :approved_xp, null: false
      t.integer :line, null: false
      t.integer :owed_xp, null: false, default: 0
      t.boolean :promised_build, null: false, default: false
      t.string :signed_email
      t.datetime :signed_at
      t.references :decided_by, foreign_key: { to_table: :users }
      t.datetime :decided_at
      t.timestamps
    end
    add_index :ticket_claims, [ :status, :created_at ]
  end
end
