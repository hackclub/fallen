# Off until an admin turns it on at /admin/flags: until then /shop is the coming soon page.
class AddShopFlag < ActiveRecord::Migration[8.1]
  def up
    Flipper.add("shop")
  end

  def down
    Flipper.remove("shop")
  end
end
