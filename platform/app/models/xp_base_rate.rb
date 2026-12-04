# frozen_string_literal: true

# Brings XP made before User#base_rate_xp? existed in line with it: replaying someone's ledger in the order it was
# made, every journal after the one that took them to the final stage's XP is worth its hours at 1x, and team rewards
# paid after it are taken back. The entry that crossed keeps what it earned, as it would today. Entries are updated
# or discarded, never deleted, so their versions show what each was worth before.
module XpBaseRate
  REWARDS = %w[weekly_bonus team_win].freeze

  Change = Data.define(:entry, :amount) do
    def discard? = amount.zero?
    def taken = entry.amount - amount
  end

  module_function

  def changes(user)
    entries = user.xp_entries.kept.order(:created_at, :id).to_a
    minutes = Journal.where(id: entries.select { it.kind == "journal" }.map(&:source_id)).pluck(:id, Arel.sql("COALESCE(reviewed_minutes, duration_minutes)")).to_h
    total = 0
    entries.filter_map do |entry|
      change = change_for(entry, minutes) if total >= Evolution::STAGE_XP.last
      total += change ? change.amount : entry.amount
      change
    end
  end

  def apply!(user, changes)
    XpEntry.transaction do
      changes.each do |change|
        change.discard? ? change.entry.discard : change.entry.update!(amount: change.amount, multiplier: 1)
      end
    end
    user.reload
  end

  # `minutes` is each journal's Journal#counted_minutes, by id.
  def change_for(entry, minutes)
    return Change.new(entry, 0) if entry.kind.in?(REWARDS)
    return unless entry.kind == "journal" && minutes[entry.source_id]

    amount = XpEntry.journal_xp(minutes[entry.source_id], 1)
    Change.new(entry, amount) if amount < entry.amount
  end
end
