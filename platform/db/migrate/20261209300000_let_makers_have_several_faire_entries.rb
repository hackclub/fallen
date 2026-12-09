# Some makers show more than one project at Maker Faire Shenzhen, so a person can have several FaireEntries.
class LetMakersHaveSeveralFaireEntries < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    remove_index :faire_entries, :user_id, unique: true, algorithm: :concurrently
    add_index :faire_entries, :user_id, algorithm: :concurrently
  end
end
