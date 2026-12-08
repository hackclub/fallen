# frozen_string_literal: true

# One order's page for staff: the address, its HCB grant and who did what. Preload `:sent_by`, `:closed_by` too; the grant is only looked up for items that have one.
class AdminShopOrderDetailSerializer < AdminShopOrderSerializer
  typelize address: "Record<string, string> | null", address_error: [ :string, nullable: true ],
           flights_confirmed_at: [ :string, nullable: true ], buyer_slack_id: [ :string, nullable: true ],
           sent_by: "Person | null", closed_by: "Person | null",
           grant: "{ status: string; amount_cents: number; error: string | null; hcb_url: string | null } | null"
  attributes :address_error, :flights_confirmed_at
  attribute(:address, &:address_data)
  attribute(:buyer_slack_id) { |order| order.user.slack_id }
  attribute(:grant) do |order|
    grant = order.shop_item.grant? ? order.shop_grant : nil
    grant && { status: grant.status, amount_cents: grant.amount_cents, error: grant.error, hcb_url: grant.hcb_id && "#{Hcb.host}/grants/#{grant.hcb_id}" }
  end
  one :sent_by, resource: PersonSerializer
  one :closed_by, resource: PersonSerializer
end
