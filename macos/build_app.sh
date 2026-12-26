#!/bin/bash
# Compile la version Swift de eSLIFY et assemble « eSLIFY.app » à la racine du projet,
# avec l'icône, l'identifiant de bundle habituel et la signature stable (_tools/sign_app.sh).
# Usage : macos/build_app.sh [dossier de sortie]   (par défaut : racine du projet)
#         ESLIFY_DEV=1 macos/build_app.sh             version de dev « eSLIFY Dev » (bundle …dev) dans dev/work/build
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
OUT_DIR="${1:-$ROOT}"
APP_NAME="eSLIFY"
BUNDLE_ID="local.stephan.eslify"  # inchangé d'une version à l'autre : macOS garde les autorisations
VERSION="2.1.3"
APP_FILE="$APP_NAME"
if [ "${ESLIFY_DEV:-}" = "1" ]; then
    OUT_DIR="${1:-$ROOT/dev/work/build}"
    BUNDLE_ID="$BUNDLE_ID.dev"
    APP_FILE="$APP_NAME Dev"
    mkdir -p "$OUT_DIR"
fi
APP="$OUT_DIR/$APP_FILE.app"
ICON="$ROOT/assets/icon.icns"

[[ -f "$ICON" ]] || { echo "❌ Introuvable : $ICON" >&2; exit 1; }

echo "→ Traductions"
python3 "$HERE/gen_strings.py"

echo "→ Tests"
swift test --package-path "$HERE" -q

echo "→ Compilation"
swift build --package-path "$HERE" -c release -q
BIN="$(swift build --package-path "$HERE" -c release --show-bin-path)/$APP_NAME"

echo "→ Assemblage"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$APP_NAME"
cp "$ICON" "$APP/Contents/Resources/icon.icns"
# Police très lisible (Atkinson Hyperlegible Next, licence OFL) et sa licence
mkdir -p "$APP/Contents/Resources/fonts"
cp "$ROOT/assets/fonts/AtkinsonHyperlegibleNext.ttf" "$ROOT/assets/fonts/OFL.txt" "$APP/Contents/Resources/fonts/"
# Langues déclarées : les panneaux système (choix de dossier…) suivent la langue du Mac
for lang in fr en it es; do mkdir -p "$APP/Contents/Resources/$lang.lproj"; done
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
    <key>CFBundleName</key><string>$APP_NAME</string>
    <key>CFBundleDisplayName</key><string>$APP_NAME</string>
    <key>CFBundleExecutable</key><string>$APP_NAME</string>
    <key>CFBundleIconFile</key><string>icon.icns</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$VERSION</string>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleLocalizations</key><array><string>fr</string><string>en</string><string>it</string><string>es</string></array>
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSPrincipalClass</key><string>NSApplication</string>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key><string>Skyrim plugin</string>
            <key>CFBundleTypeRole</key><string>Viewer</string>
            <key>LSHandlerRank</key><string>Alternate</string>
            <key>CFBundleTypeExtensions</key><array><string>esp</string><string>esm</string><string>esl</string></array>
        </dict>
    </array>
</dict>
</plist>
PLIST

# Signature stable avec _tools/sign_app.sh (certificat local) ; sans lui (compilation depuis
# le dépôt GitHub seul), signature ad hoc pour que l'appli se lance quand même.
SIGN_APP="$ROOT/../_tools/sign_app.sh"
if [ -x "$SIGN_APP" ]; then
    "$SIGN_APP" "$APP"
else
    echo "_tools/sign_app.sh absent : signature ad hoc."
    codesign --force --deep --sign - "$APP"
fi
echo "✓ Application créée : $APP"
