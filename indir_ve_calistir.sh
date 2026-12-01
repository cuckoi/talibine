#!/usr/bin/env bash
set -e

REPO_URL="https://github.com/cuckoi/talibine"
TARGET_DIR="$HOME/talibine"

# 1. Clone the repository
git clone "$REPO_URL" "$TARGET_DIR"
cd "$TARGET_DIR"

# 2. Fetch Flutter packages and iOS CocoaPods dependencies
flutter pub get
(cd ios && pod install)

# 3. Open the Xcode workspace (always .xcworkspace, not .xcodeproj)
open "$TARGET_DIR/ios/Runner.xcworkspace"

