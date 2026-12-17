#!/bin/bash
# Build SecondScreen and install it in /Applications.

set -e

PROJECT="SecondScreen.xcodeproj"
SCHEME="SecondScreen"
TEMP_BUILD_DIR=$(mktemp -d /tmp/secondscreen_build.XXXXXX)
APP_NAME="SecondScreen.app"
INSTALL_PATH="/Applications/$APP_NAME"

cleanup() {
    rm -rf "$TEMP_BUILD_DIR"
}
trap cleanup EXIT

echo "Building $SCHEME..."

xcodebuild \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration Release \
    SYMROOT="$TEMP_BUILD_DIR" \
    CODE_SIGN_IDENTITY="-" \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGNING_ALLOWED=NO \
    -quiet

echo "Installing in /Applications..."

# Quit any running instance.
killall SecondScreen 2>/dev/null || true

# Replace the installed version.
rm -rf "$INSTALL_PATH"
cp -r "$TEMP_BUILD_DIR/Release/$APP_NAME" "$INSTALL_PATH"

# Register with LaunchServices.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
    -f "$INSTALL_PATH"

echo "Installation complete: $INSTALL_PATH"
open -a "$INSTALL_PATH"
