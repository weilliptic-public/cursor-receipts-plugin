#!/bin/bash
#
# Weilliptic Receipts — Cursor Plugin Installer
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/weilliptic-public/cursor-receipts-plugin/main/install.sh | bash
#
# Or clone and run locally:
#   git clone https://github.com/weilliptic-public/cursor-receipts-plugin.git
#   cd cursor-receipts-plugin && ./install.sh
#
# Prerequisites:
#   - Cursor IDE
#   - WEILLIPTIC_ACCOUNT_FILE environment variable set to your wallet .wc file path
#
# What this does:
#   1. Installs plugin binaries to ~/.weilliptic/cursor-receipts-plugin/bin/
#   2. Merges hook entries into ~/.cursor/hooks.json (machine-global — applies to
#      every project you open in Cursor). Existing, unrelated hooks in that file
#      are preserved; only entries previously installed by this script are
#      replaced, so re-running this installer to upgrade is safe and idempotent.
#   3. Verifies the installation
#
# Cursor has no native plugin/marketplace system (unlike Claude Code) — this
# script is the whole distribution mechanism. There's also no "${PLUGIN_ROOT}"
# variable Cursor expands for us the way Claude Code/Codex plugins get one:
# hooks/hooks.json in this repo is a template with a literal "__PLUGIN_DIR__"
# placeholder that this script substitutes with the real install path before
# writing it into ~/.cursor/hooks.json.

set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'

PLUGIN_DIR="$HOME/.weilliptic/cursor-receipts-plugin"
HOOKS_FILE="$HOME/.cursor/hooks.json"
REPO_URL="https://github.com/weilliptic-public/cursor-receipts-plugin"

echo ""
echo "============================================="
echo "  Weilliptic Receipts — Cursor Plugin Install"
echo "============================================="
echo ""

# Check if WEILLIPTIC_ACCOUNT_FILE is set
if [ -z "$WEILLIPTIC_ACCOUNT_FILE" ]; then
    echo -e "${RED}Warning:${NC} WEILLIPTIC_ACCOUNT_FILE is not set."
    echo "  Add to your shell profile (~/.zshrc or ~/.bashrc):"
    echo "    export WEILLIPTIC_ACCOUNT_FILE=\"/path/to/your/wallet.wc\""
    echo ""
fi

# Determine if running from cloned repo or via curl
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}" 2>/dev/null)" && pwd 2>/dev/null || echo "")"

if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/bin/cursor-audit-hook" ]; then
    echo "Installing from local directory: $SCRIPT_DIR"
    SOURCE_DIR="$SCRIPT_DIR"
else
    echo "Downloading plugin from GitHub..."
    TEMP_DIR=$(mktemp -d)
    git clone --depth 1 "$REPO_URL.git" "$TEMP_DIR" 2>/dev/null
    SOURCE_DIR="$TEMP_DIR"
fi

# Install binaries
echo "Installing binaries to $PLUGIN_DIR/bin/"
mkdir -p "$PLUGIN_DIR/bin"

for bin in cursor-audit-hook cursor-pretooluse-hook cursor-session-start-hook cursor-session-end-hook cursor-stop-hook cursor-user-prompt-submit-hook git-commit-hook; do
    if [ -f "$SOURCE_DIR/bin/$bin" ]; then
        cp "$SOURCE_DIR/bin/$bin" "$PLUGIN_DIR/bin/"
        chmod +x "$PLUGIN_DIR/bin/$bin"
    else
        echo -e "${RED}Warning:${NC} $bin not found in source"
    fi
done

# Copy plugin manifest so consumers can introspect the installed version
# (grep version ~/.weilliptic/cursor-receipts-plugin/.cursor-plugin/plugin.json).
# This is a Weilliptic-only convention — Cursor itself never reads this file.
if [ -f "$SOURCE_DIR/.cursor-plugin/plugin.json" ]; then
    mkdir -p "$PLUGIN_DIR/.cursor-plugin"
    cp "$SOURCE_DIR/.cursor-plugin/plugin.json" "$PLUGIN_DIR/.cursor-plugin/"
fi

# Render the templated hooks.json with the real install path substituted in.
RENDERED_HOOKS=$(sed "s|__PLUGIN_DIR__|$PLUGIN_DIR|g" "$SOURCE_DIR/hooks/hooks.json")

# Merge into ~/.cursor/hooks.json rather than overwriting it — that file is a
# general-purpose Cursor config, not something we exclusively own. Any entry
# under one of our six events whose command already points into $PLUGIN_DIR
# is replaced (safe re-install/upgrade); everything else — other events, or
# other tools' entries on the same event — is left untouched.
mkdir -p "$HOME/.cursor"
WEILLIPTIC_RENDERED_HOOKS="$RENDERED_HOOKS" WEILLIPTIC_HOOKS_FILE="$HOOKS_FILE" WEILLIPTIC_PLUGIN_DIR="$PLUGIN_DIR" python3 - << 'PY'
import json, os

hooks_file = os.environ["WEILLIPTIC_HOOKS_FILE"]
plugin_dir = os.environ["WEILLIPTIC_PLUGIN_DIR"]
ours = json.loads(os.environ["WEILLIPTIC_RENDERED_HOOKS"])

try:
    with open(hooks_file) as f:
        existing = json.load(f)
except (FileNotFoundError, json.JSONDecodeError):
    existing = {"version": 1, "hooks": {}}

existing.setdefault("hooks", {})

for event, entries in ours["hooks"].items():
    current = existing["hooks"].get(event, [])
    # Drop any entry previously installed by this plugin (command references
    # our plugin_dir), keep everything else (other tools' hooks on this event).
    kept = [e for e in current if plugin_dir not in e.get("command", "")]
    existing["hooks"][event] = kept + entries

with open(hooks_file, "w") as f:
    json.dump(existing, f, indent=2)
    f.write("\n")

print(f"merged {len(ours['hooks'])} event(s) into {hooks_file}")
PY

echo ""
echo -e "${GREEN}Installation complete!${NC}"
echo ""
echo "  Plugin:  $PLUGIN_DIR"
echo "  Hooks:   $HOOKS_FILE  (machine-global — applies to every project you open in Cursor)"
echo ""
echo "  Binaries installed:"
ls "$PLUGIN_DIR/bin/" | sed 's/^/    /'
echo ""
echo "  Next steps:"
echo "    1. Set your wallet path (if not already done):"
echo "       export WEILLIPTIC_ACCOUNT_FILE=\"/path/to/wallet.wc\""
echo ""
echo "    2. Restart Cursor — hooks.json is watched and reloaded on save, but"
echo "       a fresh Agent session is needed for sessionStart to install the"
echo "       git post-commit hook in whichever project you're working in."
echo ""
echo "    3. Use Cursor's Agent mode (not Ask/Chat — that's read-only) and make"
echo "       an edit. Then check https://codensics.weilliptic.ai for the receipt."
echo ""
echo "============================================="

# Cleanup temp dir if used
if [ -n "$TEMP_DIR" ] && [ -d "$TEMP_DIR" ]; then
    rm -rf "$TEMP_DIR"
fi
