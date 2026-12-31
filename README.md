# XCStrings Delta

English | [简体中文](README_zh.md)

[![CI](https://github.com/lyy12377/xcstrings-delta/actions/workflows/ci.yml/badge.svg)](https://github.com/lyy12377/xcstrings-delta/actions/workflows/ci.yml)
· [API Reference](docs/API.md)
· [Git & Project Mode](docs/GIT.md)
· [Format Specifiers](docs/FORMAT_PARSER.md)
· [Validation Notes](docs/VALIDATION.md)
· [Changelog](CHANGELOG.md)
· [MIT License](LICENSE)

Static delta validator and CI gate for Xcode String Catalogs (`.xcstrings`) — detecting newly introduced translation gaps, format argument mismatches, and silent validation coverage regressions without requiring Xcode.

Available in three forms backed by the same MoonBit analysis core:

- **MoonBit Core Library (`lyy12377/xcstrings_delta`)**: Pure in-memory analyzer depending only on `moonbitlang/core`, with no filesystem or Node.js runtime requirement.
- **Read-Only JS CLI**: Cross-platform CLI (macOS, Linux, Windows) supporting single files, directory scans, and read-only Git diffs.
- **Local Review Studio**: Zero-dependency browser UI for interactive inspection, in-memory edits, and JSON/Markdown report export.

## Why XCStrings Delta?

Introducing localization checks into an established Apple codebase typically fails under two common approaches:

| Approach | Failure Mode |
| --- | --- |
| **Full-catalog check** | Pre-existing findings block every PR until all historical localization debt is resolved. |
| **Count-based diff** | Suffers from error masking: resolving two legacy gaps while introducing two new regressions leaves total errors unchanged (`3 → 3`) and passes CI. |
| **Structural-identity delta** | Tracks each finding by `(key, locale, path, rule, argIndex)` and blocks only `introduced` errors while preserving visibility into legacy debt. |

Using the bundled fixtures (`fixtures/base.xcstrings` vs `fixtures/head.xcstrings`, target locale `zh-Hans`), both snapshots contain **3 total errors**, yet `diff` blocks because 2 errors are newly introduced:

| String Key | Change in Head | Status | Blocks CI |
| --- | --- | --- | --- |
| `files.count` | Argument `#1` changed from `%lld` to `%@` | `introduced` | Yes |
| `new.title` | Added key without `zh-Hans` localization | `introduced` | Yes |
| `old.gap` | Missing `zh-Hans` in both snapshots | `existing` | No |
| `fixed.title` | Added `zh-Hans` localization | `resolved` | No |
| `retired.title` | Key removed from catalog | `retired` (`key removed`) | No |

## Core Capabilities

- **Delta Diffing & Gating**
  - Classifies every finding as `introduced`, `existing`, `resolved`, or `retired` (with explicit retirement reasons) in `diff` mode, or inventories all `current` findings in `check` mode.
  - Emits deterministic text, JSON v1, JSON v2, and Markdown PR review summaries with strict exit codes.
- **Git & Multi-Catalog Support**
  - Diffs committed refs (`--base`, `--head`, `--merge-base`), staged changes (`--staged`), or recursively scans project directories (`check --project`).
  - Reads immutable Git blobs directly via `git cat-file`, preserving issue history across Git-detected renames without touching the working tree.
- **Format Validation & Coverage Guarantees**
  - Parses String Catalog `1.0` and `1.1` across direct strings, `plural`, `device`, and `substitution` branches; excludes `shouldTranslate: false` and `extractionState: "stale"`.
  - Validates positional reordering (`%2$lld`, `%1$@`), escaped `%%`, and static/dynamic width and precision; records explicit `skips` rather than guessing on unsupported syntax.
  - Supports `--fail-on coverage-loss` to block when a previously verified format string degrades to `unverified` (silent coverage loss).
  - Provides CLDR 46 cardinal plural completeness checks (`en`, `zh-Hans`, `ja`, `ru`, `pl`, `ar`), single-level static named substitution diagnostics, and opt-in `--source-policy key-candidate` in `json-v2` and `markdown`.
- **Multi-Form Delivery**
  - Embed as a pure MoonBit package, execute as a Node.js CLI in CI, or inspect diffs interactively in local Review Studio.

## Quick Start

### CLI (Minimal Delta Diff)

Build the JS CLI once from the repository root and assign the artifact path to `DELTA_CLI`:

```bash
moon build --target js
DELTA_CLI=_build/js/debug/build/cmd/main/main.js
```

Run a no-change diff first (3 `existing` errors, `blocking=0`, exit code `0`):

```bash
node "$DELTA_CLI" diff fixtures/head.xcstrings fixtures/head.xcstrings --locale zh-Hans
```

Now compare `base` against `head` (3 current errors, `blocking=2`, exit code `1`):

```bash
node "$DELTA_CLI" diff fixtures/base.xcstrings fixtures/head.xcstrings --locale zh-Hans
```

```text
diff  current errors=3  blocking=2
  "zh-Hans"  errors=3  blocking=2
introduced error "zh-Hans" "files.count" [] argument_type #1  Expected %lld, found %@
resolved error "zh-Hans" "fixed.title" [] missing_locale  No direct localization
introduced error "zh-Hans" "new.title" [] missing_locale  No direct localization
existing error "zh-Hans" "old.gap" [] missing_locale  No direct localization
retired error "zh-Hans" "retired.title" [] missing_locale  No direct localization (key removed)
```

### MoonBit Library

Run the bundled executable example directly:

```bash
moon run examples/basic
```

Or call the public root package (`@delta`) in memory:

```moonbit
fn gate(base : String, head : String) -> Bool raise @delta.InputError {
  let analysis = @delta.analyze_diff(
    base,
    head,
    { locales: ["zh-Hans", "ko"] },
    fail_on_coverage_loss=true,
  )
  println(analysis.render_text())
  analysis.blocks()
}
```

Use `@delta.check` / `@delta.diff` for the v1 `Report` API, or `@delta.analyze` / `@delta.analyze_diff` for v2 coverage, plural, substitution, and Markdown rendering. See [docs/API.md](docs/API.md).

## Installation & Requirements

### Prerequisites

| Tool | Requirement | Notes |
| --- | --- | --- |
| [MoonBit](https://www.moonbitlang.com/download/) | `moonc >= 1.0.0-rc3` | Verify with `moon version --all` or `node scripts/check-toolchain.mjs` |
| [Node.js](https://nodejs.org/) | `22.3+` | Required for the JS CLI (CI tests on Node.js 24) |
| Git | Modern Git (`--no-lazy-fetch`) | Required only for Git `diff` modes |
| Python | `3.9+` *(optional)* | For serving local Studio or running `scripts/consumer.py` |

### MoonBit Library (`lyy12377/xcstrings_delta`)

Module metadata in `moon.mod` declares `lyy12377/xcstrings_delta` at candidate version `0.3.0`. Declare the dependency in your `moon.mod` and import the root package in `moon.pkg`:

```text
// moon.mod
import {
  "lyy12377/xcstrings_delta@0.3.0",
}
```

```text
// moon.pkg
import {
  "lyy12377/xcstrings_delta" @delta,
}
```

For local consumption before or independent of `mooncakes.io` publication, clone this repository alongside your module and initialize a MoonBit workspace:

```bash
moon work init xcstrings-delta your-app
```

Registry resolution via `mooncakes.io` applies once `0.3.0` is published by the maintainer. Full consumer setup and API contracts are documented in [docs/API.md](docs/API.md).

### CLI

```bash
git clone https://github.com/lyy12377/xcstrings-delta.git
cd xcstrings-delta
moon build --target js
DELTA_CLI=_build/js/debug/build/cmd/main/main.js
```

Commands can also be invoked without a separate build step via `moon run cmd/main --target js -- <args>`.

### Local Review Studio

Build the static bundle (compiles `web/core` with `moon build --target js --release`) and serve it on localhost:

```bash
node web/build.mjs
python -m http.server 8000 --bind 127.0.0.1 --directory _build/studio
```

Open [http://127.0.0.1:8000](http://127.0.0.1:8000).

## Workflow Examples

All CLI examples below assume `DELTA_CLI=_build/js/debug/build/cmd/main/main.js`.

### 1. Git PR & Pre-Commit Gate

Validate only `.xcstrings` files modified since diverging from `origin/main`, formatted as a Markdown PR review summary (ensure CI fetches the base ref history):

```bash
node "$DELTA_CLI" diff \
  --base origin/main --merge-base \
  --locale zh-Hans --locale ja \
  --format markdown
```

Validate staged index changes before committing (subsequent unstaged edits do not affect `--staged`):

```bash
node "$DELTA_CLI" diff --staged --locale zh-Hans --format json
```

Modified and renamed catalogs are diffed independently (Git rename detection preserves issue history); added/copied catalogs mark findings as `introduced`; deleted catalogs mark findings as `retired` (`catalog removed`). See [docs/GIT.md](docs/GIT.md) for the project JSON schema.

### 2. Blocking Silent Coverage Loss (`--fail-on coverage-loss`)

In `fixtures/coverage/`, a translator changes `"%lld 个文件"` to `"%.2Q 个文件"`. Because `%Q` is outside the supported specifier grammar, argument verification is skipped rather than guessed.

Default `diff` reports `0` errors and exits `0`:

```bash
node "$DELTA_CLI" diff \
  fixtures/coverage/base.xcstrings fixtures/coverage/head.xcstrings \
  --locale zh-Hans
```

```text
diff  current errors=0  blocking=0
  "zh-Hans"  errors=0  blocking=0
Partial coverage: 1 skipped checks
skip head "zh-Hans" "files.count" [] target: unsupported: unknown conversion
```

Enabling `--fail-on coverage-loss` catches the `checked_pass → unverified` transition and exits `1`:

```bash
node "$DELTA_CLI" diff \
  fixtures/coverage/base.xcstrings fixtures/coverage/head.xcstrings \
  --locale zh-Hans --fail-on coverage-loss
```

```text
diff  current errors=0  blocking=0
  "zh-Hans"  errors=0  blocking=0
Partial coverage: 1 skipped checks
skip head "zh-Hans" "files.count" [] target: unsupported: unknown conversion
Gate  legacy errors=0  coverage loss=1  blocking=1
lost "zh-Hans" "files.count" [] argument_signature: target: unsupported: unknown conversion
```

With `--format json-v2`, `decision.coverageBlocking` equals `1` and `decision.coverageReasons` enumerates each affected locale, key, branch path, and unverified reason.

### 3. Interactive Review in Local Studio

After starting Studio at [http://127.0.0.1:8000](http://127.0.0.1:8000), you can:

- Inspect three built-in scenarios: equal error counts with new regressions, zero-error coverage loss, and Russian plural branch gaps (with CLDR integer examples `1`, `2`, `5` for `one` / `few` / `many`).
- Load local `.xcstrings` files (read strictly in memory, no network requests), edit the Head JSON copy, toggle coverage-loss gating, and export JSON v2 or Markdown reports.

## CLI Reference

### Command Synopsis

```text
check FILE                                               --locale TAG [...] [options]
check --project DIR                                      --locale TAG [...] [options]
diff BASE HEAD                                           --locale TAG [...] [options]
diff --base REF [--head REF] [--merge-base] [--repo DIR] --locale TAG [...] [options]
diff --staged [--repo DIR]                               --locale TAG [...] [options]
--help | -h
```

### Options

| Group | Option | Default | Description |
| --- | --- | --- | --- |
| **Mode** | `--project DIR` | — | `check` only. Recursively scan `DIR` for `.xcstrings` files (skips `.git` and symlinks; rejects a symlink root). |
| **Mode** | `--base REF` | — | `diff` only. Base Git commit or ref. |
| **Mode** | `--head REF` | `HEAD` | `diff --base` only. Target Git commit or ref. |
| **Mode** | `--merge-base` | off | `diff --base` only. Diff from `git merge-base <base> <head>` to `<head>`. |
| **Mode** | `--staged` | off | `diff` only. Diff `HEAD` (or `EMPTY` before first commit) against `INDEX`. |
| **Mode** | `--repo DIR` | `.` | Git `diff` only. Path to the Git repository. |
| **Core** | `--locale TAG` | *(required)* | Target locale to check. Repeatable; case-sensitive exact match, deduplicated and sorted. Must not equal `sourceLanguage`. |
| **Core** | `-h`, `--help` | — | Standalone only. Print usage and exit `0`. |
| **Output & Gating** | `--format FMT` | `text` | Output format: `text`, `json` (v1), `json-v2`, or `markdown`. |
| **Output & Gating** | `--fail-on coverage-loss` | off | `diff` with `text`, `json-v2`, or `markdown` only. Exit `1` on any `lost` argument check. |
| **Output & Gating** | `--source-policy key-candidate` | off | `json-v2` or `markdown` only. Report parameterized keys lacking an explicit source record in `candidates` without affecting formal coverage or gating. |

**Constraints**: Positional file arguments, `--project`, `--base`, and `--staged` are mutually exclusive. Repeating any option other than `--locale` exits `2`. Both sides of `diff` must share the same `sourceLanguage` (`version` `1.0` and `1.1` may be mixed). Quote paths containing spaces.

### Validation Rules

| Rule / Category | Severity | Condition |
| --- | --- | --- |
| `missing_locale` | `error` | Active key has no direct localization record for the target locale. |
| `argument_missing` / `argument_extra` / `argument_type` | `error` | Parsed format argument signature differs from the explicit source branch ([specifier table](docs/FORMAT_PARSER.md)). |
| `empty_value` | `warning` | Target `stringUnit.value` is empty or whitespace-only. |
| `review_state` | `warning` | `stringUnit.state` is absent or not `"translated"`. |
| `skips` (`partial: true`) | `info` | Explicit record of unverified locations (missing explicit source, unmatched branch, blank text, unsupported format, unknown variation). |
| Enhanced (`json-v2` / `markdown`) | `info` / `warning` | CLDR 46 cardinal plural categories, single-level static named substitution bindings, and opt-in `candidates` ([details](docs/API.md)). |

### Exit Codes & Output Contract

| Exit Code | Meaning |
| --- | --- |
| `0` | Pass — no blocking findings (warnings, `existing` errors, or `skips` may still be present). |
| `1` | Block — `check` found current errors, `diff` found `introduced` errors, or `--fail-on coverage-loss` detected `lost` coverage. |
| `2` | Invalid invocation or input error (bad flags, Git failure, I/O or UTF-8 decode error, malformed/duplicate JSON keys, unsupported schema, or mismatched `sourceLanguage`). |

**Machine-readable stream contract**:
- In `json` and `json-v2` modes, `stdout` emits exactly one JSON object on exit `0` or `1`, with `stderr` empty.
- On exit `2`, `stdout` is strictly empty and the diagnostic message is written to `stderr`.
- Translation values and file paths are omitted from single-file JSON reports; key names and relative project paths are included, so review sensitivity before publishing logs.

## Design Boundaries & Scope

### Non-Goals

- **Static structural analysis only**: Does not evaluate translation semantics, nor are results verified against macOS/Xcode or Foundation at runtime.
- **No implicit fallback inference**: Does not infer OS runtime locale fallback chains; absence of a direct localization is reported explicitly, and unsupported syntax is recorded in `skips` rather than guessed.
- **Read-only by design**: Does not infer renamed string keys, auto-translate, rewrite catalogs, or invoke `git checkout` / `git add`.

### Current Scope

- **Catalog schema**: String Catalog `1.0` and `1.1`, branch nesting up to depth 32, Git command output buffer up to 128 MiB.
- **CLDR 46 plural categories**: Exact locale tag lookup for `en`, `zh-Hans`, `ja`, `ru`, `pl`, and `ar`.
- **Named substitutions**: Single-level static bindings (`argNum` + supported `formatSpecifier`); nested or ambiguous bindings remain `unverified`.
- **Local Studio**: Per-file upload limit of 32 MiB; editor jump highlights a target JSON string literal only when it occurs uniquely in the Head document.

## Development & Verification

Core local verification commands:

```bash
moon check --deny-warn
moon test
moon build --target js
node scripts/smoke.mjs
```

<details>
<summary>Full local verification checklist (mirrors CI)</summary>

Run the complete matrix executed in [.github/workflows/ci.yml](.github/workflows/ci.yml):

```bash
moon version --all
node scripts/check-toolchain.mjs
moon check --deny-warn
moon build
moon test
moon check --target js --deny-warn
moon build --target js
moon test --target js
moon run examples/basic
moon run examples/basic --target js
node scripts/smoke.mjs
node scripts/git-integration.mjs
node scripts/coverage-integration.mjs
node web/build.mjs
npm ci --prefix web --ignore-scripts
npm --prefix web test
moon fmt
moon info
git diff --exit-code
moon package --list
python scripts/consumer.py
```

- **External regression suite** (downloads pinned public `.xcstrings` snapshots from CotEditor and Pearcleaner, verifies results, and removes temporary files):
  ```bash
  node scripts/regression.mjs
  ```
- **Browser tests**: Default to installed Chrome; set `DELTA_BROWSER=msedge` to use Microsoft Edge.
- Acceptance tracking and regression logs are maintained in [docs/ACCEPTANCE.md](docs/ACCEPTANCE.md) and [docs/VALIDATION.md](docs/VALIDATION.md).

</details>

## References & Licenses

- Specifications referenced: [Apple Xcode String Catalog](https://developer.apple.com/documentation/xcode/localizing-and-varying-text-with-a-string-catalog) and [Apple String Format Specifiers](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/Strings/Articles/formatSpecifiers.html).
- Public `.xcstrings` files from CotEditor and Pearcleaner are fetched only by pinned URLs in `scripts/regression.mjs` and are not vendored in this repository.
- **XCStrings Delta**: [MIT License](LICENSE).
- **Third-party dependencies & data**:
  - [MoonBit Core](https://github.com/moonbitlang/core): Apache-2.0.
  - [Playwright Core](https://github.com/microsoft/playwright/blob/main/LICENSE) (dev-only for `web/` browser tests, excluded from the MoonBit package): Apache-2.0.
  - Plural category examples generated from [Unicode CLDR 46](https://github.com/unicode-org/cldr/blob/release-46/common/supplemental/plurals.xml): Unicode-3.0 ([docs/UNICODE-LICENSE.txt](docs/UNICODE-LICENSE.txt)).
