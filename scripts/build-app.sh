#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_NAME="ClockWork.app"
APP_DIR="$DIST_DIR/$APP_NAME"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

INSTALL=false

for arg in "$@"; do
  case "$arg" in
    --install)
      INSTALL=true
      ;;
    -h|--help)
      echo "Usage: $0 [--install]"
      echo ""
      echo "Builds ClockWork in release mode and packages dist/ClockWork.app."
      echo "  --install   Install ClockWork.app to /Applications (or ~/Applications)"
      echo "              and symlink the clockwork CLI to ~/.local/bin/clockwork."
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

echo "Building ClockWork (release)..."
cd "$ROOT_DIR"
swift build -c release

BIN_DIR="$(swift build -c release --show-bin-path)"
APP_BIN="$BIN_DIR/ClockWorkApp"
CLI_BIN="$BIN_DIR/clockwork"

if [[ ! -x "$APP_BIN" ]]; then
  echo "Error: ClockWorkApp binary not found at $APP_BIN" >&2
  exit 1
fi

if [[ ! -x "$CLI_BIN" ]]; then
  echo "Error: clockwork CLI binary not found at $CLI_BIN" >&2
  exit 1
fi

echo "Assembling $APP_DIR..."
rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$APP_BIN" "$MACOS_DIR/ClockWork"
cp "$CLI_BIN" "$MACOS_DIR/clockwork-cli"
chmod +x "$MACOS_DIR/ClockWork" "$MACOS_DIR/clockwork-cli"

if command -v vtool >/dev/null 2>&1 && command -v xcrun >/dev/null 2>&1; then
  MINOS="$(vtool -show-build "$MACOS_DIR/ClockWork" | awk '/minos/{print $2; exit}')"
  SDK_VER="$(xcrun --sdk macosx --show-sdk-version)"
  if [[ -n "$MINOS" && -n "$SDK_VER" ]]; then
    echo "Patching Mach-O LC_BUILD_VERSION (minos=$MINOS, sdk=$SDK_VER)..."
    vtool -set-build-version macos "$MINOS" "$SDK_VER" -replace "$MACOS_DIR/ClockWork" -output "$MACOS_DIR/ClockWork"
  fi
fi

if command -v xcrun >/dev/null 2>&1 && [[ -d "$ROOT_DIR/Resources/ClockWork.icon" ]]; then
  echo "Compiling app icon from Resources/ClockWork.icon..."
  xcrun actool "$ROOT_DIR/Resources/ClockWork.icon" \
    --compile "$RESOURCES_DIR" \
    --app-icon ClockWork \
    --enable-on-demand-resources NO \
    --development-region en \
    --target-device mac \
    --minimum-deployment-target 14.0 \
    --platform macosx \
    --output-partial-info-plist /dev/null >/dev/null
fi

if [[ -d "$ROOT_DIR/Resources/MenuBarIcon" ]]; then
  cp "$ROOT_DIR/Resources/MenuBarIcon/MenuBarIcon.png" "$RESOURCES_DIR/"
  cp "$ROOT_DIR/Resources/MenuBarIcon/MenuBarIcon@2x.png" "$RESOURCES_DIR/"
fi

cat > "$CONTENTS_DIR/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleDisplayName</key>
  <string>ClockWork</string>
  <key>CFBundleExecutable</key>
  <string>ClockWork</string>
  <key>CFBundleIconFile</key>
  <string>ClockWork</string>
  <key>CFBundleIconName</key>
  <string>ClockWork</string>
  <key>CFBundleIdentifier</key>
  <string>com.clockwork.app</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>ClockWork</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>CFBundleURLTypes</key>
  <array>
    <dict>
      <key>CFBundleURLName</key>
      <string>com.clockwork.app</string>
      <key>CFBundleURLSchemes</key>
      <array>
        <string>clockwork</string>
      </array>
    </dict>
  </array>
</dict>
</plist>
PLIST

if command -v codesign >/dev/null 2>&1; then
  echo "Ad-hoc signing $APP_DIR..."
  codesign --force --deep --sign - "$APP_DIR" >/dev/null 2>&1 || true
fi

echo "Built $APP_DIR"

if [[ "$INSTALL" == true ]]; then
  if [[ -w "/Applications" ]]; then
    TARGET_APPS="/Applications"
  else
    TARGET_APPS="$HOME/Applications"
    mkdir -p "$TARGET_APPS"
  fi

  INSTALLED_APP="$TARGET_APPS/$APP_NAME"
  echo "Installing $APP_NAME to $INSTALLED_APP..."
  rm -rf "$INSTALLED_APP"
  cp -R "$APP_DIR" "$INSTALLED_APP"

  CLI_LINK_DIR="$HOME/.local/bin"
  mkdir -p "$CLI_LINK_DIR"
  ln -sf "$INSTALLED_APP/Contents/MacOS/clockwork-cli" "$CLI_LINK_DIR/clockwork"
  echo "Symlinked CLI to $CLI_LINK_DIR/clockwork"

  if [[ ":$PATH:" != *":$CLI_LINK_DIR:"* ]]; then
    echo "Note: $CLI_LINK_DIR is not in your PATH. Add 'export PATH=\"\$HOME/.local/bin:\$PATH\"' to your shell profile."
  fi
fi
