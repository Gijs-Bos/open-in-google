#!/bin/bash
# Installs "Open in Google": double-click a .csv or .docx on your Mac and it opens
# in Google Sheets or Google Docs.
#
# Run from a clone of the repo:   bash install.sh
# Or without cloning:             curl -fsSL https://raw.githubusercontent.com/gijs-bos/open-in-google/main/install.sh | bash
set -euo pipefail

REPO_RAW="https://raw.githubusercontent.com/gijs-bos/open-in-google/main"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || echo "")"

# Install folder: the clone itself, or ~/open-in-google when piped from curl,
# so the README's paths are right for both.
if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/open_in_google.py" ]; then
  APP_DIR="$SCRIPT_DIR"
else
  APP_DIR="${OPEN_IN_GOOGLE_DIR:-$HOME/open-in-google}"
  mkdir -p "$APP_DIR"
  echo "==> Downloading open_in_google.py and uninstall.sh"
  curl -fsSL "$REPO_RAW/open_in_google.py" -o "$APP_DIR/open_in_google.py"
  curl -fsSL "$REPO_RAW/uninstall.sh" -o "$APP_DIR/uninstall.sh"
fi
chmod +x "$APP_DIR/open_in_google.py"

APP="$HOME/Applications/Open in Google.app"
BUNDLE_ID="io.github.gijs-bos.open-in-google"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
mkdir -p "$HOME/Applications"
echo "==> Installing into $APP_DIR"

echo "==> Finding Python 3.10 or newer"
PY=""
for c in /opt/homebrew/bin/python3 /usr/local/bin/python3 /opt/homebrew/bin/python3.13 /opt/homebrew/bin/python3.12 /usr/bin/python3; do
  if [ -x "$c" ] && "$c" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)' 2>/dev/null; then
    PY="$c"; break
  fi
done
if [ -z "$PY" ]; then
  if ! xcode-select -p >/dev/null 2>&1; then
    echo "No Python found. A window will ask to install the Command Line Tools: click Install, then run this installer again."
    xcode-select --install || true
    exit 1
  fi
  PY=/usr/bin/python3
fi
echo "    using $PY ($("$PY" --version))"

echo "==> Installing Google libraries in $APP_DIR/.venv"
"$PY" -m venv "$APP_DIR/.venv"
"$APP_DIR/.venv/bin/pip" install --quiet --upgrade pip
"$APP_DIR/.venv/bin/pip" install --quiet google-api-python-client google-auth-oauthlib pyobjc-framework-CoreServices

echo "==> Building $APP"
rm -rf "$APP"
cat > "$APP_DIR/launcher.applescript" <<ASEOF
on open theItems
	set args to ""
	repeat with f in theItems
		set args to args & " " & quoted form of (POSIX path of f)
	end repeat
	do shell script quoted form of "$APP_DIR/.venv/bin/python" & " " & quoted form of "$APP_DIR/open_in_google.py" & args & " >> " & quoted form of "$APP_DIR/log.txt" & " 2>&1 &"
end open

on run
	display dialog "Open in Google is installed. Double-click any .csv or .docx file to open it in Google Sheets or Google Docs." with title "Open in Google" buttons {"OK"} default button "OK"
end run
ASEOF
osacompile -o "$APP" "$APP_DIR/launcher.applescript"

"$APP_DIR/.venv/bin/python" - "$APP/Contents/Info.plist" "$BUNDLE_ID" <<'PLEOF'
import plistlib, sys
path, bundle_id = sys.argv[1], sys.argv[2]
with open(path, "rb") as fh:
    p = plistlib.load(fh)
p["CFBundleIdentifier"] = bundle_id
p["CFBundleName"] = "Open in Google"
p["CFBundleDocumentTypes"] = [
    {"CFBundleTypeName": "CSV file", "CFBundleTypeRole": "Editor", "LSHandlerRank": "Alternate",
     "LSItemContentTypes": ["public.comma-separated-values-text"]},
    {"CFBundleTypeName": "Excel workbook", "CFBundleTypeRole": "Editor", "LSHandlerRank": "Alternate",
     "LSItemContentTypes": ["org.openxmlformats.spreadsheetml.sheet", "com.microsoft.excel.xls"]},
    {"CFBundleTypeName": "Word document", "CFBundleTypeRole": "Editor", "LSHandlerRank": "Alternate",
     "LSItemContentTypes": ["org.openxmlformats.wordprocessingml.document", "com.microsoft.word.doc"]},
]
with open(path, "wb") as fh:
    plistlib.dump(p, fh)
PLEOF
codesign --force --deep --sign - "$APP"
"$LSREGISTER" -f "$APP"

echo "==> Making it the default app for .csv and .docx"
"$APP_DIR/.venv/bin/python" - "$BUNDLE_ID" <<'DEFEOF'
import sys
from CoreServices import LSSetDefaultRoleHandlerForContentType, LSCopyDefaultRoleHandlerForContentType, kLSRolesAll
bid = sys.argv[1]
for uti in ["public.comma-separated-values-text", "org.openxmlformats.wordprocessingml.document"]:
    err = LSSetDefaultRoleHandlerForContentType(uti, kLSRolesAll, bid)
    now = LSCopyDefaultRoleHandlerForContentType(uti, kLSRolesAll)
    print(f"    {uti}: {'OK' if str(now).lower() == bid.lower() else 'NOT SET (error ' + str(err) + ')'}")
DEFEOF

echo
if [ -f "$APP_DIR/credentials.json" ]; then
  echo "Done. Double-click a .csv or .docx file to test it."
else
  echo "Done, one step left: put your Google OAuth client file at"
  echo "    $APP_DIR/credentials.json"
  echo "See 'Google Cloud setup' in the README. Then double-click a .csv or .docx file."
fi
