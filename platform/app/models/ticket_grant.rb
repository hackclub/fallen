# frozen_string_literal: true

# Staff letting someone qualify for the trip without the XP or an approved project, with a memo saying why. Their
# TicketLine drops to 0, so the claim button shows on their home page; they claim it themselves and promise the rest
# like anyone else (TicketClaim.claim!), and the claim approves itself.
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

  # Grants `user` the chance to claim, or raises TicketClaim::Refused saying why not.
  def self.grant!(user, memo:, by:)
    raise TicketClaim::Refused, "Say why in the memo" if memo.to_s.strip.blank?
    raise TicketClaim::Refused, "#{user.display_name} already has a ticket" if TicketClaim.exists?(user:, status: "approved")
    raise TicketClaim::Refused, "#{user.display_name} was already granted one" if exists?(user:)

    create!(user:, memo: memo.to_s.strip, granted_by: by)
  rescue ActiveRecord::RecordNotUnique
    raise TicketClaim::Refused, "#{user.display_name} was already granted one"
  end
end
