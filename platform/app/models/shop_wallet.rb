# frozen_string_literal: true

# What the shop's pages show about the person's balance (ShopBalance), as props.
module ShopWallet
  module_function

  def props(user)
    return nil if user.nil? || user.trial?

    balance = ShopBalance.new(user)
    {
      xp: balance.xp, qualifying_xp: ShopBalance::QUALIFYING_XP, to_go: balance.to_go, balance: balance.balance,
      spent: balance.spent, funding: balance.funding, approved_xp: balance.approved_xp, waiting_xp: balance.waiting_xp,
      event_min_approved_xp: ShopBalance::EVENT_MIN_APPROVED_XP, event_unlocked: balance.event_unlocked?
    }
  end
end
