#!/usr/bin/env bash
set -euo pipefail

if ! command -v flutter >/dev/null 2>&1; then
  rm -rf /tmp/flutter-sdk
  git clone --depth 1 --branch 3.50.1 https://github.com/flutter/flutter.git /tmp/flutter-sdk
  git config --global --add safe.directory /tmp/flutter-sdk
  export PATH="/tmp/flutter-sdk/bin:$PATH"
fi

flutter config --no-analytics
flutter pub get
flutter build web --release
