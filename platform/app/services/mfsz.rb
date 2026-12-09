# frozen_string_literal: true

# mfsz.hackclub.com, the static Maker Faire Shenzhen gallery (the repo's mfsz/ folder). It builds from
# /api/faire/entries, so a change to an entry shows once Orchard rebuilds it: MFSZ_DEPLOY_HOOK is that deployment's
# deploy webhook URL. Without it (development, tests) nothing rebuilds.
module Mfsz
  ORIGIN = "https://mfsz.hackclub.com"

  module_function

  def configured? = ENV["MFSZ_DEPLOY_HOOK"].present?

  def rebuild!
    response = Faraday.new { |f| f.options.timeout = 20 }.post(ENV.fetch("MFSZ_DEPLOY_HOOK"))
    raise "mfsz rebuild failed (#{response.status})" unless response.success?
  end
end
