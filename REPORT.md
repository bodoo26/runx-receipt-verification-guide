# Runx Receipt Verification Guide Report

## What Was Created

- A focused README that explains how runx receipts connect execution,
  content-addressing, authority evidence, and offline verification.
- A runnable Bash smoke test that creates a temporary read-only skill, executes
  one harness case, and verifies the emitted Ed25519-signed receipt.
- Structured evidence describing the audience, public-support purpose,
  concrete observations, and planned canonical URL.

## Where It Will Live

The intended public home is:

<https://github.com/bodoo26/runx-receipt-verification-guide>

The repository is currently local-only. Publication will happen separately
after local review, so the evidence records `publication_status` as `pending`
instead of claiming the URL is already live.

## Why This Is Authentic Support

- It solves a specific onboarding and troubleshooting problem rather than
  repeating generic product praise.
- It links readers to [runx](https://github.com/runxhq/runx) while providing
  independently useful commands they can execute and inspect.
- It uses an original smoke script and explanation written for this guide; it
  is not star proof, a screenshot, copied marketing text, or a recycled bounty
  artifact.
- It is suitable for the author's own GitHub repository, where technical
  documentation and open-source examples are expected content.

## Reader and Maintainer Value

- A new user can prove the complete harness-to-receipt-to-verdict path with one
  command.
- A skill author can diagnose whether a failure comes from signing
  configuration, missing verification trust, or modified receipt content.
- A maintainer can reuse the machine-verdict checks in CI or ask contributors
  to attach equivalent evidence.
- A future contributor can inspect a minimal skill package and see how
  `SKILL.md`, `X.yaml`, receipt signing, and offline verification fit together.

## Validation Plan

- Execute `./scripts/runx-receipt-smoke.sh`.
- Confirm the harness reports one passing case.
- Confirm the receipt verdict reports valid digest, content address, and
  production Ed25519 signature.
- Validate `evidence.json` with a strict JSON parser.
- Check that the README contains a direct runx link and this report contains at
  least three substantive bullet points.
