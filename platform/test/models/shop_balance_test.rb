require "test_helper"

class ShopBalanceTest < ActiveSupport::TestCase
  setup { @user = users(:member) }

  test "every XP past qualifying is balance, and spending never lowers XP" do
    give(@user, ShopBalance::QUALIFYING_XP + 130)
    balance = ShopBalance.new(@user.reload)
    assert_equal 130, balance.balance, "the fixtures' 20 journal XP wait for review"

    ShopOrder.place!(user: @user, item: shop_items(:stipend), quantity: 1)
    assert_equal ShopBalance::QUALIFYING_XP + 150, @user.reload.xp
    assert_equal 30, ShopBalance.new(@user).balance
  end

  test "journal XP counts once an approved design or build covers it, after any cut, and bonuses count as earned" do
    give(@user, ShopBalance::QUALIFYING_XP)
    @user.xp_entries.create!(kind: "team_win", amount: 10, day: Date.current)
    balance = ShopBalance.new(@user.reload)
    assert_equal 20, balance.waiting_xp
    assert_equal 10, balance.balance

    submit_design(projects(:station)).update!(status: "approved")
    balance = ShopBalance.new(@user.reload)
    assert_operator balance.approved_xp, :>, 0
    assert_equal @user.xp - balance.waiting_xp - ShopBalance::QUALIFYING_XP, balance.balance
    waiting = balance.waiting_xp
    before = balance.balance

    journal = journals(:first)
    journal.update!(reviewed_minutes: 15)
    XpEntry.sync(journal)
    assert_operator ShopBalance.new(@user.reload).balance, :<, before
    assert_equal waiting, ShopBalance.new(@user).waiting_xp, "a cut lowers the journal, it doesn't send it back to review"
  end

  test "below qualifying there's no balance yet" do
    balance = ShopBalance.new(@user)
    assert_equal ShopBalance::QUALIFYING_XP - 20, balance.to_go
    assert_operator balance.balance, :<, 0
    assert_nil balance.reached_at
  end

  test "funding approved after reaching qualifying comes out of the balance, earlier funding doesn't" do
    before = submit_design(projects(:station)).tap { it.update!(status: "approved") }
    GrantPayout.create!(submission: before, user: @user, amount_cents: 5_000, created_at: 3.days.ago)
    give(@user, ShopBalance::QUALIFYING_XP, at: 2.days.ago)

    after = submit_design(projects(:unlinked)).tap { it.update!(status: "approved") }
    GrantPayout.create!(submission: after, user: @user, amount_cents: 2_050, created_at: 1.day.ago)

    balance = ShopBalance.new(@user.reload)
    assert balance.reached_at
    assert_equal 21, balance.funding # $20.50 counts as 21
    assert_equal 20 - 21, balance.balance
  end

  test "approved XP counts only journals an approved submission covered, after any cut" do
    assert_equal 0, ShopBalance.new(@user).approved_xp

    submission = submit_design(projects(:station))
    assert_equal 0, ShopBalance.new(@user).approved_xp, "still waiting for review"

    submission.update!(status: "approved")
    covered = projects(:station).journals.kept.where(created_at: ..submission.created_at).includes(:xp_entry).sum { it.xp.to_i }
    assert_operator covered, :>, 0
    assert_equal covered, ShopBalance.new(@user).approved_xp

    journal = journals(:first)
    journal.update!(reviewed_minutes: 15)
    XpEntry.sync(journal)
    assert_operator ShopBalance.new(@user).approved_xp, :<, covered
  end

  test "general and travel items need the balance, event items need approved XP and saying they're coming" do
    balance = ShopBalance.new(@user)
    assert_match "more approved XP", balance.refusal(shop_items(:sticker))
    assert_match "more approved XP", balance.refusal(shop_items(:stipend))
    assert_match "approved XP", balance.refusal(shop_items(:hotel), flights: true)

    stub_approved(ShopBalance::EVENT_MIN_APPROVED_XP + 1) do |unlocked|
      assert_match "coming to the event", unlocked.refusal(shop_items(:hotel))
      assert_nil unlocked.refusal(shop_items(:hotel), flights: true)
    end

    stub_approved(ShopBalance::EVENT_MIN_APPROVED_XP) do |exactly|
      assert_match "approved XP", exactly.refusal(shop_items(:hotel), flights: true), "more than 300, not 300"
    end
  end

  test "qualifying for the trip unlocks event items without the approved XP" do
    assert_not ShopBalance.new(@user).event_unlocked?

    TicketGrant.create!(user: @user, granted_by: users(:admin), memo: "Organiser")
    balance = ShopBalance.new(@user)
    assert balance.event_unlocked?
    assert_nil balance.refusal(shop_items(:hotel), flights: true)
  end

  private

  def give(user, amount, at: Time.current)
    user.xp_entries.create!(kind: "transfer", amount:, day: at.to_date, created_at: at)
  end

  def stub_approved(xp)
    balance = ShopBalance.new(@user)
    balance.instance_variable_set(:@journal_xp, [ xp, 0 ])
    yield balance
  end
end
