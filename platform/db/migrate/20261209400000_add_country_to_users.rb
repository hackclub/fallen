# Where someone lives, as the two-letter code on their main Hack Club Auth address, so mfsz.hackclub.com's map can show
# where everyone who qualified for the trip comes from (FaireCountriesJob).
class AddCountryToUsers < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_column :users, :country, :string, limit: 2
    add_index :users, :country, algorithm: :concurrently
  end
end
