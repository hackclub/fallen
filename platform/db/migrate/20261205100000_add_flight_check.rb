# The flight check over the dashboard (FlightCheck): when each person answered it, every answer for /admin/flight-checks,
# and the bump it can send a waiting design, which puts it at the front of the review queue.
class AddFlightCheck < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_column :users, :flight_check_seen_at, :datetime
    add_column :submissions, :bumped_at, :datetime
    add_index :submissions, :bumped_at, algorithm: :concurrently

    create_table :flight_check_answers do |t|
      t.references :user, null: false, foreign_key: true
      t.string :answer, null: false
      t.boolean :bumped, null: false, default: false
      t.integer :xp, null: false
      t.string :design, null: false
      t.timestamps
    end
    add_index :flight_check_answers, [ :answer, :created_at ]
    add_index :flight_check_answers, :created_at
  end
end
