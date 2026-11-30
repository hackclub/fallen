class AddAlreadyBuiltToSubmissions < ActiveRecord::Migration[8.1]
  def change
    add_column :submissions, :already_built, :boolean, default: false, null: false
  end
end
