class AddOptionsToShop < ActiveRecord::Migration[8.1]
  def change
    add_column :shop_items, :options, :string, array: true, default: [], null: false
    add_column :shop_orders, :options, :string, array: true, default: [], null: false
  end
end
