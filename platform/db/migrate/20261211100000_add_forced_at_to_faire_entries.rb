# When staff chose to show a Maker Faire entry on mfsz before it was finished (FaireEntry#published?).
class AddForcedAtToFaireEntries < ActiveRecord::Migration[8.1]
  def change
    add_column :faire_entries, :forced_at, :datetime
  end
end
