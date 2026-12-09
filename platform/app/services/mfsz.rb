# frozen_string_literal: true

# mfsz.hackclub.com, the static Maker Faire Shenzhen gallery (the repo's mfsz/ folder). It reads /api/faire/entries
# every minute and rebuilds itself when they change (mfsz/scripts/serve.sh), so Fallen never has to tell it anything.
module Mfsz
  ORIGIN = "https://mfsz.hackclub.com"
end
