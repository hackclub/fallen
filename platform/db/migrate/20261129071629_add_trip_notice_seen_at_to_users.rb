class AddTripNoticeSeenAtToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :trip_notice_seen_at, :datetime
  end
end
