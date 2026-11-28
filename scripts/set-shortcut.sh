#!/usr/bin/env bash
# Copyright (C) 2026 Alexander Giagoulas
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Assigns a macOS keyboard shortcut to "Apply Leica Film Style to Selected Photos"
# in Lightroom Classic. Quit and reopen Lightroom afterwards.
#
# Usage: scripts/set-shortcut.sh [shortcut]     (default: ^l = Control-L)
# Modifiers: ^ Control   ~ Option   $ Shift   @ Command
# Examples:  scripts/set-shortcut.sh '^l'      Control-L
#            scripts/set-shortcut.sh '@~f'     Command-Option-F
#
# Remove it in System Settings > Keyboard > Keyboard Shortcuts > App Shortcuts.

set -euo pipefail

BUNDLE_ID="com.adobe.LightroomClassicCC7"
# Lightroom indents plug-in menu items with three spaces; the title must match exactly.
MENU_TITLE="   Apply Leica Film Style to Selected Photos"

if [[ "$(uname)" != "Darwin" ]]; then
  echo "This script only works on macOS." >&2
  exit 1
fi

spec="${1:-^l}"
valid='^[~@$^]+[a-zA-Z0-9]$'
if [[ ! "$spec" =~ $valid ]]; then
  echo "Invalid shortcut '$spec'. Use one or more of ^ ~ \$ @ followed by one letter or digit, e.g. '^l'." >&2
  exit 1
fi
spec="$(printf '%s' "$spec" | tr '[:upper:]' '[:lower:]')"

defaults write "$BUNDLE_ID" NSUserKeyEquivalents -dict-add "$MENU_TITLE" "$spec"
echo "Saved shortcut '$spec' for \"${MENU_TITLE#   }\"."
echo "Quit and reopen Lightroom Classic for it to take effect."
