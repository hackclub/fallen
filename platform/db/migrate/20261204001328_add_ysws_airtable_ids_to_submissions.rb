# A team's approved design is one YSWS row per person who journaled on it, so each person's row id is kept by user id.
class AddYswsAirtableIdsToSubmissions < ActiveRecord::Migration[8.1]
  def change
    add_column :submissions, :ysws_airtable_ids, :jsonb, default: {}, null: false
  end
end
