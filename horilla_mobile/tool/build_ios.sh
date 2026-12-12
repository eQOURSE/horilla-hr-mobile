#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
if [[ "$(uname -s)" != Darwin ]]; then
  echo "Run this build on a Mac with Xcode installed." >&2
  exit 1
fi

team_id="${EQOURSE_APPLE_TEAM_ID:-}"
ios_client_id="${EQOURSE_GOOGLE_IOS_CLIENT_ID:-}"
build_number="${1:-21}"
if [[ ! "$team_id" =~ ^[A-Z0-9]{10}$ ]]; then
  echo "Set EQOURSE_APPLE_TEAM_ID to the 10-character Apple Developer Team ID." >&2
  exit 1
fi
if [[ ! "$ios_client_id" =~ ^[0-9]+-[a-z0-9-]+\.apps\.googleusercontent\.com$ ]]; then
  echo "Set EQOURSE_GOOGLE_IOS_CLIENT_ID to the iOS OAuth client ID from eqourse-work." >&2
  exit 1
fi
if [[ ! "$build_number" =~ ^[1-9][0-9]*$ ]]; then
  echo "Pass a positive build number." >&2
  exit 1
fi

command -v xcodebuild >/dev/null
command -v pod >/dev/null
command -v flutter >/dev/null

cat > ios/Flutter/eQOURSE.local.xcconfig <<EOF
EQOURSE_APPLE_TEAM_ID = $team_id
EQOURSE_GOOGLE_IOS_CLIENT_ID = $ios_client_id
EQOURSE_GOOGLE_IOS_URL_SCHEME = com.googleusercontent.apps.${ios_client_id%.apps.googleusercontent.com}
EOF

flutter pub get
flutter build ipa --release --build-number="$build_number" \
  --dart-define=GOOGLE_SERVER_CLIENT_ID=42440863049-ibaf9e15fr9dpea7eki51810afb5btld.apps.googleusercontent.com
