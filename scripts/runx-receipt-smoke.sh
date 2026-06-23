#!/usr/bin/env bash

set -euo pipefail

RUNX_CLI_VERSION="${RUNX_CLI_VERSION:-0.6.13}"
KEEP_RUNX_SMOKE_TMP="${KEEP_RUNX_SMOKE_TMP:-0}"
KID="runx-receipt-smoke-$$"
WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/runx-receipt-smoke.XXXXXX")"
SKILL_DIR="$WORK_DIR/echo-receipt"
RECEIPT_DIR="$WORK_DIR/receipts"
HARNESS_JSON="$WORK_DIR/harness.json"
VERIFY_JSON="$WORK_DIR/verify.json"

cleanup() {
  if [[ "$KEEP_RUNX_SMOKE_TMP" == "1" ]]; then
    printf 'Temporary smoke workspace retained at %s\n' "$WORK_DIR"
  else
    rm -rf "$WORK_DIR"
  fi
}
trap cleanup EXIT

for command in node npx; do
  if ! command -v "$command" >/dev/null 2>&1; then
    printf 'ERROR: required command not found: %s\n' "$command" >&2
    exit 1
  fi
done

mkdir -p "$SKILL_DIR" "$RECEIPT_DIR"

cat >"$SKILL_DIR/SKILL.md" <<'EOF'
---
name: receipt-smoke-echo
description: Echo a bounded message for a local runx receipt verification smoke test.
source:
  type: cli-tool
  command: sh
  args:
    - ./run.sh
  timeout_seconds: 10
  sandbox:
    profile: readonly
    cwd_policy: skill-directory
inputs:
  message:
    type: string
    required: true
    description: Message to echo.
runx:
  input_resolution:
    required:
      - message
---

Echo one bounded message without external side effects.
EOF

cat >"$SKILL_DIR/X.yaml" <<'EOF'
skill: receipt-smoke-echo
version: "0.1.0"

catalog:
  kind: skill
  audience: public
  visibility: public
  role: context

harness:
  cases:
    - name: echoes-bounded-message
      inputs:
        message: receipt-smoke-ok
      expect:
        status: sealed

runners:
  default:
    default: true
    type: cli-tool
    command: sh
    args:
      - ./run.sh
    inputs:
      message:
        type: string
        required: true
        description: Message to echo.
EOF

cat >"$SKILL_DIR/run.sh" <<'EOF'
#!/bin/sh
printf '%s' "${RUNX_INPUT_MESSAGE:-}"
EOF
chmod +x "$SKILL_DIR/run.sh"

KEY_MATERIAL="$(
  node <<'NODE'
const {
  createPrivateKey,
  createPublicKey,
  randomBytes,
} = require("node:crypto");

const seed = randomBytes(32);
const pkcs8Prefix = Buffer.from("302e020100300506032b657004220420", "hex");
const privateKey = createPrivateKey({
  key: Buffer.concat([pkcs8Prefix, seed]),
  format: "der",
  type: "pkcs8",
});
const spki = createPublicKey(privateKey).export({
  format: "der",
  type: "spki",
});

process.stdout.write(seed.toString("base64") + "\n");
process.stdout.write(spki.subarray(-32).toString("base64") + "\n");
NODE
)"
SIGNING_SEED_BASE64="${KEY_MATERIAL%%$'\n'*}"
VERIFY_PUBLIC_KEY_BASE64="${KEY_MATERIAL#*$'\n'}"

export RUNX_RECEIPT_SIGN_KID="$KID"
export RUNX_RECEIPT_SIGN_ED25519_SEED_BASE64="$SIGNING_SEED_BASE64"
export RUNX_RECEIPT_SIGN_ISSUER_TYPE="hosted"

printf 'Using runx CLI %s\n' "$RUNX_CLI_VERSION"
npx --yes "@runxhq/cli@$RUNX_CLI_VERSION" --version
npx --yes "@runxhq/cli@$RUNX_CLI_VERSION" \
  harness "$SKILL_DIR" \
  -R "$RECEIPT_DIR" \
  --json >"$HARNESS_JSON"

node - "$HARNESS_JSON" <<'NODE'
const fs = require("node:fs");
const report = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
if (report.status !== "passed" || report.case_count !== 1) {
  console.error("Harness did not pass exactly one case.");
  process.exit(1);
}
NODE

RECEIPT_FILE="$(
  find "$RECEIPT_DIR" -type f -name '*.json' ! -name 'index.json' -print |
    head -n 1
)"
if [[ -z "$RECEIPT_FILE" ]]; then
  printf 'ERROR: harness did not write a receipt JSON file.\n' >&2
  exit 1
fi

export RUNX_RECEIPT_VERIFY_KID="$KID"
export RUNX_RECEIPT_VERIFY_ED25519_PUBLIC_KEY_BASE64="$VERIFY_PUBLIC_KEY_BASE64"

npx --yes "@runxhq/cli@$RUNX_CLI_VERSION" \
  verify \
  --receipt "$RECEIPT_FILE" \
  --json >"$VERIFY_JSON"

node - "$VERIFY_JSON" <<'NODE'
const fs = require("node:fs");
const verdict = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
const checks = [
  ["valid", verdict.valid === true],
  ["digest", verdict.digest?.status === "valid"],
  ["content address", verdict.content_address?.status === "valid"],
  ["signature mode", verdict.signature?.mode === "production"],
  ["signature", verdict.signature?.status === "valid"],
  ["findings", Array.isArray(verdict.findings) && verdict.findings.length === 0],
];
const failed = checks.filter(([, passed]) => !passed);
if (failed.length > 0) {
  console.error(`Verification failed: ${failed.map(([name]) => name).join(", ")}`);
  process.exit(1);
}
NODE

printf '%s\n' \
  'PASS: runx harness emitted a receipt with a valid digest, content address, and Ed25519 signature.'
