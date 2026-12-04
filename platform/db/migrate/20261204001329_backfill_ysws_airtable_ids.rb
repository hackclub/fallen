# The rows sent so far were each the submitter's.
class BackfillYswsAirtableIds < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def up
    safety_assured do
      execute <<~SQL
        UPDATE submissions SET ysws_airtable_ids = jsonb_build_object(user_id::text, ysws_airtable_id)
        WHERE ysws_airtable_id IS NOT NULL
      SQL
    end
  end

  def down; end
end
