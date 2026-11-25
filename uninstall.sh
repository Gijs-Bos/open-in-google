#!/bin/bash
# Removes the "Open in Google" app. Your files in Google Drive are not touched.
# macOS falls back to another app for .csv and .docx (or asks you to choose one).
set -euo pipefail
APP="$HOME/Applications/Open in Google.app"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

if [ -d "$APP" ]; then
  "$LSREGISTER" -u "$APP" || true
  rm -rf "$APP"
  echo "Removed $APP"
else
  echo "Nothing to remove at $APP"
fi
echo "The install folder (with credentials.json, token.json and .venv) is left in place. Delete it yourself if you no longer need it."
echo "To pick a new default app: right-click a .csv or .docx file, Get Info, Open with, choose the app, Change All."
