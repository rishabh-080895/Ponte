#!/usr/bin/env bash
# Ponte setup — generates Ponte.xcodeproj from project.yml using xcodegen.
# Installs xcodegen (via Homebrew) if it isn't already on your system.

set -euo pipefail

cd "$(dirname "$0")"

if [[ ! -f "Config.xcconfig" ]]; then
  echo "→ Config.xcconfig not found. Creating one from the example."
  cp Config.xcconfig.example Config.xcconfig
  echo "  Edit Config.xcconfig and paste your Anthropic API key before building."
fi

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "→ xcodegen not installed."
  if command -v brew >/dev/null 2>&1; then
    echo "  Installing via Homebrew…"
    brew install xcodegen
  else
    cat <<'EOF'

  Homebrew is not installed. Install it with:
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  Then re-run ./setup.sh.

  Alternatively install xcodegen directly from source:
    git clone https://github.com/yonaskolb/XcodeGen.git
    cd XcodeGen
    make install

EOF
    exit 1
  fi
fi

echo "→ Running xcodegen…"
xcodegen

echo "✓ Done. Open Ponte.xcodeproj in Xcode, set your signing team, and run on a real iPhone."
