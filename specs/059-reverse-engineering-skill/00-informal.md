# 059 — Vendor `reverse-engineering` skill (`zhaoxuya520/reverse-skill`)

## Goal
Vendor the audited `reverse-engineering` skill from `https://github.com/zhaoxuya520/reverse-skill`
(indexed on Skills Directory as `zhaoxuya520-reverse-engineering`, MIT license, pinned at commit
`b972ad0e90f26d8f044828f004da22a4a585da12`) into this repository under `skills/reverse-engineering/`,
following the same vendoring conventions used for `skills/hallmark/` and `skills/modern-web-guidance/`.

## Requirements
1. **Vendor the skill files under `skills/reverse-engineering/`**:
   - Copy `skills/reverse-engineering/` (all 25 Markdown files including `SKILL.md`, `references/`,
     and `dsl-vm-reverse/SKILL.md`) from `https://github.com/zhaoxuya520/reverse-skill` at commit
     `b972ad0e90f26d8f044828f004da22a4a585da12`.
   - Copy the upstream `LICENSE` file (MIT) to `skills/reverse-engineering/LICENSE`.
   - Strip the leading UTF-8 BOM (`U+FEFF`) from `skills/reverse-engineering/tools-advanced.md` so all
     files are clean UTF-8 without BOM.
   - Ensure no executable scripts, binaries, hooks, or symlinks are added under
     `skills/reverse-engineering/`.
   - Ensure `skills/reverse-engineering/SKILL.md` and `skills/reverse-engineering/dsl-vm-reverse/SKILL.md`
     pass `scripts/check-skills.sh` with 0 errors and 0 warnings (valid frontmatter, name matching
     parent directory, description <= 1024 chars, compatibility <= 500 chars, <= 500 lines, no nested
     `references/` links).

2. **Wire into repository documentation and references**:
   - Add an entry for `reverse-engineering` in `docs/OFFICIAL_REFERENCES.md` recording the upstream
     URL (`https://github.com/zhaoxuya520/reverse-skill`), Skills Directory listing
     (`https://www.skillsdirectory.com/skills/zhaoxuya520-reverse-engineering`), pinned commit SHA
     (`b972ad0e90f26d8f044828f004da22a4a585da12`), and MIT license.
   - Add `reverse-engineering/` to the `skills/` directory tree in `README.md`.
   - Add a bullet in `AGENTS.md` under `## Reading the Standards` pointing to
     `skills/reverse-engineering/SKILL.md` for binary, APK, WASM, firmware, and obfuscated target
     reverse-engineering tasks (noting offline-first analysis and avoiding uploading proprietary
     binaries to third-party web decompilers).

3. **Verification & Tests**:
   - Add bats acceptance tests under `scripts/tests/ac-059-reverse-engineering-skill.bats` covering
     all acceptance scenarios (vendored skill files and MIT `LICENSE` exist, no executable files or
     symlinks under `skills/reverse-engineering/`, no UTF-8 BOM in `tools-advanced.md`,
     `scripts/check-skills.sh`, `scripts/check-orchestration.sh`, `scripts/check-antigravity.sh`,
     and `scripts/check-no-hardcoded-secrets.sh` pass, and `docs/OFFICIAL_REFERENCES.md`, `README.md`,
     and `AGENTS.md` contain the expected references).
   - No UI surface is touched (`Design: skipped (no UI surface)`).
