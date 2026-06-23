# Runx Receipt Signing and Verification Guide

[runx](https://github.com/runxhq/runx) executes portable skills under explicit
authority and records what happened in signed receipts. Those receipts are more
useful than a success message: they bind the executed skill, its result, its
authority evidence, and its content-addressed identity into a document that can
be checked offline.

This guide provides a small, reproducible smoke test for the receipt path. It
creates a temporary read-only skill, signs its harness receipts with an
ephemeral Ed25519 key, verifies one receipt with the matching public key, and
removes the temporary workspace afterward.

## Quick Start

Requirements:

- macOS or Linux with Bash
- Node.js 20 or newer
- npm/npx

Run:

```bash
./scripts/runx-receipt-smoke.sh
```

The script pins `@runxhq/cli` to `0.6.13` by default. Override the version when
testing another release:

```bash
RUNX_CLI_VERSION=0.6.13 ./scripts/runx-receipt-smoke.sh
```

A successful run ends with:

```text
PASS: runx harness emitted a receipt with a valid digest, content address, and Ed25519 signature.
```

Set `KEEP_RUNX_SMOKE_TMP=1` to retain the temporary skill, receipt, and JSON
verdict files for inspection:

```bash
KEEP_RUNX_SMOKE_TMP=1 ./scripts/runx-receipt-smoke.sh
```

## What the Smoke Test Proves

1. `runx harness` can execute a minimal `cli-tool` skill and seal a receipt.
2. The receipt body digest matches the canonical receipt body.
3. The receipt ID matches its content address.
4. The Ed25519 signature verifies with an explicitly trusted public key.
5. Verification is offline: the verifier reads the receipt file and local key
   material without calling an application service.

The script uses a new random signing seed for every run. The seed exists only in
the script process environment and temporary child processes; it is not printed,
committed, or reused. This is a smoke-test pattern, not production key custody.

## Signing and Verification Variables

Runx keeps signing and verification configuration separate:

| Purpose | Variables |
| --- | --- |
| Sign receipts | `RUNX_RECEIPT_SIGN_KID`, `RUNX_RECEIPT_SIGN_ED25519_SEED_BASE64`, `RUNX_RECEIPT_SIGN_ISSUER_TYPE` |
| Verify receipts | `RUNX_RECEIPT_VERIFY_KID`, `RUNX_RECEIPT_VERIFY_ED25519_PUBLIC_KEY_BASE64` |

The key IDs must match, and the verification public key must be derived from the
private signing seed. The smoke script derives the public key with Node's
built-in `crypto` module.

## Troubleshooting

### Signing variables are incomplete

Symptom:

```text
governed runtime receipt signing requires RUNX_RECEIPT_SIGN_KID,
RUNX_RECEIPT_SIGN_ED25519_SEED_BASE64, and
RUNX_RECEIPT_SIGN_ISSUER_TYPE
```

Fix: set all three signing variables together. The issuer type for a
production-style smoke receipt must be `hosted` or `ci`.

### Verification requires trusted keys

Symptom:

```text
runx verify requires trusted receipt verification keys
```

Fix: set both verification variables. A signature cannot be trusted merely
because it is well-formed.

### Signature key is missing

Check that:

- the verification key ID equals the signing key ID;
- the public key was derived from the same Ed25519 seed;
- neither key variable contains extra whitespace;
- the receipt was not copied from a different signing environment.

### Digest or content address is invalid

The receipt changed after it was sealed, or the wrong receipt file was selected.
Do not repair the JSON manually. Re-run the skill or harness and verify the new
receipt.

### Inspect the machine verdict

The verifier emits `runx.verify_verdict.v1` JSON:

```bash
runx verify --receipt path/to/receipt.json --json
```

The important fields are:

- `valid`
- `digest.status`
- `content_address.status`
- `signature.mode`
- `signature.status`
- `findings`

## Why This Matters

A contributor can use this smoke test before attaching receipt evidence to an
issue, pull request, registry package, or governed workflow. A maintainer can
use the same verdict fields in CI or review tooling. A new runx user gets one
small example that demonstrates the difference between producing a receipt and
actually verifying it.

Learn more at [runx.ai](https://runx.ai) and in the
[runx repository](https://github.com/runxhq/runx).
