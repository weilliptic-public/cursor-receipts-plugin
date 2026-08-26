# Weilliptic Receipts — Cursor Plugin

AI code provenance on [WeilChain](https://marauder.weilliptic.ai/dashboard). Every AI-generated code change is cryptographically receipted and persisted on-chain for audit, compliance, and knowledge reuse.

## Install

**One-line install:**

```bash
curl -fsSL https://raw.githubusercontent.com/weilliptic-public/cursor-receipts-plugin/main/install.sh | bash
```

**Or clone and install locally:**

```bash
git clone https://github.com/weilliptic-public/cursor-receipts-plugin.git
cd cursor-receipts-plugin
./install.sh
```

This installs the plugin to `~/.weilliptic/cursor-receipts-plugin/` and merges its hooks into `~/.cursor/hooks.json` — Cursor's **machine-global** hook config, so it applies to every project you open, not just one repo. (Cursor has no plugin/marketplace system like Claude Code — this installer, and a hooks.json entry, is the whole mechanism. Re-running the installer to upgrade is safe: it only replaces the entries it previously installed, leaving any other hooks you have configured untouched.)

## Prerequisites

- Cursor IDE
- A Weilliptic wallet export file (`.wc` format)
- Set the environment variable:
  ```bash
  export WEILLIPTIC_ACCOUNT_FILE="/path/to/your/wallet.wc"
  ```

## What It Does

Every time you use Cursor's **Agent mode** (not Ask/Chat — that's read-only and never triggers these hooks) to write or edit a file:

1. **preToolUse** — checks your token balance (blocks if exhausted)
2. **postToolUse** — builds a TraceRecord, uploads it to cloud storage, posts the receipt hash on-chain
3. **stop** — debits tokens using the real usage Cursor reports for the completed turn
4. **git commit** — consolidates all receipts under the commit hash on-chain

## Viewing Receipts

Open the [Weilliptic block explorer](https://marauder.weilliptic.ai/dashboard) or the [Codensics](https://codensics.weilliptic.ai) dashboard to view receipted changes and token usage.

## Hooks

| Event | Purpose |
|---|---|
| sessionStart | Install git post-commit hook for the current project |
| beforeSubmitPrompt | Cache the prompt for later linkage |
| preToolUse | Balance gating (free-tier cap / org token balance) |
| postToolUse | Receipt creation (TraceRecord → cloud storage → on-chain) |
| stop | Collect receipts, debit tokens from the turn's real usage |
| sessionEnd | Currently a no-op |

## Known limitation: model name under Auto

If Cursor's model selector is set to Auto, receipts and token debits will show `"default"` as the model instead of the real one — Cursor doesn't expose which model actually ran when Auto picks it. Pin a specific model to get accurate per-model attribution and billing.

## License

Proprietary — Copyright (c) Weilliptic Inc. All rights reserved.
