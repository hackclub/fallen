# frozen_string_literal: true

# A row on /admin/faire: whose entry it is, whether the public site shows it, and its booth.
class AdminFaireEntrySerializer < ApplicationSerializer
  typelize_from FaireEntry
  typelize id: :string, booth: [ :string, nullable: true ], hidden: :boolean, complete: :boolean, maker: :string, user_id: :string
  attributes :title_en, :title_zh, :booth, :updated_at
  attribute(:id) { |entry| entry.public_id }
  attribute(:hidden) { |entry| entry.hidden_at.present? }
  attribute(:complete) { |entry| entry.complete? }
  attribute(:maker) { |entry| entry.user.display_name }
  attribute(:user_id) { |entry| entry.user.public_id }
end
