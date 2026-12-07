class CreateTicketGrants < ActiveRecord::Migration[8.1]
  def change
    create_table :ticket_grants do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.references :granted_by, foreign_key: { to_table: :users }
      t.text :memo, null: false
      t.timestamps
    end
  end
end
