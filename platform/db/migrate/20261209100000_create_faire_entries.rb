# What a maker shows at Maker Faire Shenzhen: their entry on mfsz.hackclub.com, in English and Chinese (FaireEntry).
class CreateFaireEntries < ActiveRecord::Migration[8.1]
  def change
    create_table :faire_entries do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.string :category, null: false, default: "other"
      t.string :title_en, null: false, default: ""
      t.string :title_zh, null: false, default: ""
      t.string :tagline_en, null: false, default: ""
      t.string :tagline_zh, null: false, default: ""
      t.text :story_en, null: false, default: ""
      t.text :story_zh, null: false, default: ""
      t.jsonb :makers, null: false, default: []
      t.string :built_with, array: true, null: false, default: []
      t.string :link
      t.string :booth
      t.string :translation_state
      t.datetime :hidden_at
      t.timestamps
    end
    add_index :faire_entries, :hidden_at
  end
end
