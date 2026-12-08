# What the shop sells (ShopItem): the list, and one form for making or changing an item.
class Admin::ShopItemsController < Admin::ApplicationController
  FIELDS = %i[name description price category ships stock per_person_limit featured internal_note grant_cents].freeze + [ { options: [] } ]

  def index
    authorize [ :admin, ShopItem ]
    items = policy_scope([ :admin, ShopItem ]).includes(image_attachment: :blob).order(Arel.sql("discarded_at IS NOT NULL"), :price, :id)
    counts = ShopOrder.where(status: "pending").group(:shop_item_id).count
    render inertia: "Admin/ShopItems/Index", props: {
      items: AdminShopItemSerializer.render(items, counts:),
      totals: -> { ShopOrder.group(:status).count }
    }
  end

  def new
    authorize [ :admin, ShopItem ]
    render inertia: "Admin/ShopItems/Form", props: { item: nil, categories: ShopItem::CATEGORIES }
  end

  def create
    authorize [ :admin, ShopItem ]
    item = ShopItem.new(item_params)
    item.image.attach(params[:image]) if params[:image].present?
    return redirect_to new_admin_shop_item_path, inertia: { errors: item.errors.to_hash(true).transform_values(&:to_sentence) } unless item.save

    redirect_to admin_shop_items_path, notice: "#{item.name} is in the shop."
  end

  def edit
    item = find_item
    render inertia: "Admin/ShopItems/Form", props: { item: AdminShopItemSerializer.render(item), categories: ShopItem::CATEGORIES }
  end

  def update
    item = find_item
    item.assign_attributes(item_params)
    item.undiscard if params[:restore] == "1"
    item.image.attach(params[:image]) if params[:image].present?
    item.image.purge_later if params[:remove_image] == "1" && params[:image].blank?
    return redirect_to edit_admin_shop_item_path(item), inertia: { errors: item.errors.to_hash(true).transform_values(&:to_sentence) } unless item.save

    redirect_to admin_shop_items_path, notice: "Saved #{item.name}."
  end

  def destroy
    item = find_item
    item.discard
    redirect_to admin_shop_items_path, notice: "#{item.name} is out of the shop. Orders already placed are kept."
  end

  private

  def find_item
    item = ShopItem.includes(image_attachment: :blob).find_by_public_id!(params[:id])
    authorize [ :admin, item ]
    item
  end

  # Blank numbers mean no limit (or no grant).
  def item_params
    fields = params.expect(item: FIELDS)
    %i[stock per_person_limit grant_cents].each { |key| fields[key] = nil if fields.key?(key) && fields[key].blank? }
    fields
  end
end
