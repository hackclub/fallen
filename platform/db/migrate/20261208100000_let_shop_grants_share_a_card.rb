# Later orders of the same grant item top up the person's card, so several shop grants can point at one HCB grant.
class LetShopGrantsShareACard < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    remove_index :shop_grants, :hcb_id, unique: true, algorithm: :concurrently
    add_index :shop_grants, :hcb_id, algorithm: :concurrently
  end
end
