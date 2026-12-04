# frozen_string_literal: true

# One order's page for staff: the address and who did what. Preload `:sent_by`, `:closed_by` too.
class AdminShopOrderDetailSerializer < AdminShopOrderSerializer
  typelize address: "Record<string, string> | null", address_error: [ :string, nullable: true ],
           flights_confirmed_at: [ :string, nullable: true ], buyer_slack_id: [ :string, nullable: true ],
           sent_by: "Person | null", closed_by: "Person | null"
  attributes :address_error, :flights_confirmed_at
  attribute(:address, &:address_data)
  attribute(:buyer_slack_id) { |order| order.user.slack_id }
  one :sent_by, resource: PersonSerializer
  one :closed_by, resource: PersonSerializer
end
