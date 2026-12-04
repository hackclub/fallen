# frozen_string_literal: true

module PagedTable
  extend ActiveSupport::Concern

  private

  # A paginated table as props: `key` (rows) and `pagy`, worked out together, and only when asked for, so a partial
  # reload of other props (a poll, the next case) skips them. They come with the page: the server is in Germany and
  # a second request for them costs everyone 200-450ms, far more than a page of rows. `defer: true` sends them after
  # the page instead, for a table whose own queries take longer than that. The block can return extra serializer
  # params for the loaded page of records.
  def paged_table(scope, serializer, key, defer: false, &serializer_params)
    page = -> { @deferred_page ||= pagy(scope).then { |pagy, records| [ pagy, records.to_a ] } }
    rows = -> { serializer.render(page.call.last, **(serializer_params&.call(page.call.last) || {})) }
    pagy = -> { pagy_props(page.call.first) }

    if defer
      { key => InertiaRails.defer(group: "table", &rows), pagy: InertiaRails.defer(group: "table", &pagy) }
    else
      { key => rows, pagy: }
    end
  end
end
