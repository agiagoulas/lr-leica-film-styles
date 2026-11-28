-- Copyright (C) 2026 Alexander Giagoulas
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Author section at the top of this plug-in's panel in the Plug-in Manager.

local LrHttp = import "LrHttp"

local WEBSITE = "https://www.giagoulas.com"
local REPO = "https://github.com/agiagoulas/lr-leica-film-styles"

return {
  sectionsForTopOfDialog = function(f, _)
    return {
      {
        title = "About Leica Film Styles",
        f:row {
          f:static_text { title = "Author:", width_in_chars = 8 },
          f:static_text { title = "Alexander Giagoulas" },
        },
        f:row {
          f:static_text { title = "License:", width_in_chars = 8 },
          f:static_text { title = "GPL-3.0 or later. Not affiliated with Leica Camera AG or Adobe." },
        },
        f:row {
          f:push_button {
            title = "Website",
            action = function() LrHttp.openUrlInBrowser(WEBSITE) end,
          },
          f:push_button {
            title = "Source code and issues",
            action = function() LrHttp.openUrlInBrowser(REPO) end,
          },
        },
      },
    }
  end,
}
