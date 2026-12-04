class CreateShop < ActiveRecord::Migration[8.1]
  def change
    create_table :shop_items do |t|
      t.string :name, null: false
      t.text :description, null: false, default: ""
      t.integer :price, null: false
      t.string :category, null: false, default: "general"
      t.boolean :ships, null: false, default: false
      t.integer :stock
      t.integer :per_person_limit
      t.boolean :featured, null: false, default: false
      t.text :internal_note
      t.datetime :discarded_at
      t.timestamps
    end
    add_index :shop_items, :discarded_at

    create_table :shop_orders do |t|
      t.references :user, null: false, foreign_key: true
      t.references :shop_item, null: false, foreign_key: true
      t.integer :quantity, null: false, default: 1
      t.integer :unit_price, null: false
      t.integer :total, null: false
      t.string :category, null: false
      t.string :status, null: false, default: "pending"
      t.datetime :flights_confirmed_at
      t.text :address
      t.string :address_error
      t.datetime :cancel_requested_at
      t.text :cancel_reason
      t.text :staff_note
      t.datetime :sent_at
      t.references :sent_by, foreign_key: { to_table: :users }
      t.datetime :closed_at
      t.references :closed_by, foreign_key: { to_table: :users }
      t.timestamps
    end
    add_index :shop_orders, %i[status created_at]
    add_index :shop_orders, :cancel_requested_at
  end
end
