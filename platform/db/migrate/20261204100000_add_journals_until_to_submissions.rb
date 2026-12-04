# A design review covers the journals logged before it was submitted. Someone who starts building before their design
# is approved logs build journals in between; journals_until leaves those out of the design (and its YSWS row).
class AddJournalsUntilToSubmissions < ActiveRecord::Migration[8.1]
  def change
    add_column :submissions, :journals_until, :datetime
  end
end
