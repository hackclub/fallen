# frozen_string_literal: true

# A ticket staff let someone have without the XP or an approved project, with a memo saying why. Granting is closed, with
# claiming (TicketClaim): these still count as holding a ticket (User.ticket_holders) and bring their TicketLine to 0.
# == Schema Information
#
# Table name: ticket_grants
#
#  id            :bigint           not null, primary key
#  memo          :text             not null
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  granted_by_id :bigint
#  user_id       :bigint           not null
#
# Indexes
#
#  index_ticket_grants_on_granted_by_id  (granted_by_id)
#  index_ticket_grants_on_user_id        (user_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (granted_by_id => users.id)
#  fk_rails_...  (user_id => users.id)
#
class TicketGrant < ApplicationRecord
  has_paper_trail

  belongs_to :user
  belongs_to :granted_by, class_name: "User", optional: true

  validates :memo, presence: true
end
