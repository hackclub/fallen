class CreateShopGrants < ActiveRecord::Migration[8.1]
  def change
    add_column :shop_items, :grant_cents, :integer

    create_table :shop_grants do |t|
      t.references :shop_order, null: false, foreign_key: true, index: { unique: true }
      t.references :user, null: false, foreign_key: true
      t.integer :amount_cents, null: false
      t.string :status, null: false, default: "pending"
      t.string :hcb_id, index: { unique: true }
      t.text :error
      t.datetime :sent_at
      t.timestamps
    end
    add_index :shop_grants, :status
  end
end
