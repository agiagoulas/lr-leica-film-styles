-- Copyright (C) 2026 Alexander Giagoulas
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Custom, searchable catalog field holding the camera's film style.
-- Shows in the Metadata panel under "Leica Film Styles" (or "All Plug-in Metadata"),
-- in the Library Filter, and as a Smart Collection rule.
return {
  metadataFieldsForPhotos = {
    {
      id = "leicaStyle",
      title = "Leica Film Style",
      dataType = "string",
      readOnly = true,
      searchable = true,
      browsable = true,
    },
  },
  schemaVersion = 1,
}
