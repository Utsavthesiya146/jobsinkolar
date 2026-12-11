#!/bin/sh
set -e

# Xcode Cloud post-clone script to install Flutter and generate iOS build files.
cd "$CI_PRIMARY_REPOSITORY_PATH"

git clone https://github.com/flutter/flutter.git --depth 1 -b stable "$HOME/flutter"
export PATH="$PATH:$HOME/flutter/bin"

flutter precache --ios
flutter pub get
flutter build ios --config-only --release --no-codesign

if [ -f ios/Podfile ]; then
  HOMEBREW_NO_AUTO_UPDATE=1 brew install cocoapods || true
  cd ios && pod install
fi

exit 0