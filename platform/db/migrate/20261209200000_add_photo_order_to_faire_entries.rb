# The order a maker dragged their Maker Faire photos into (FaireEntry#ordered_photos); attachments have none of their own.
class AddPhotoOrderToFaireEntries < ActiveRecord::Migration[8.1]
  def change
    add_column :faire_entries, :photo_order, :bigint, array: true, null: false, default: []
  end
end
