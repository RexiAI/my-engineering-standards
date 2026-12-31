# Tasks — 059-reverse-engineering-skill

Design: skipped (no UI surface)

## Task 1 — Vendor `skills/reverse-engineering/` and upstream MIT license
- Copy all 25 Markdown files from `https://github.com/zhaoxuya520/reverse-skill` (`skills/reverse-engineering/`, commit `b972ad0e90f26d8f044828f004da22a4a585da12`) into `skills/reverse-engineering/`.
- Copy the upstream MIT `LICENSE` to `skills/reverse-engineering/LICENSE`.
- Strip the leading UTF-8 BOM (`U+FEFF`) from `skills/reverse-engineering/tools-advanced.md`.
- Confirm zero executable files, binaries, hooks, or symlinks exist under `skills/reverse-engineering/`.
- Confirm `scripts/check-skills.sh` exits 0 with 0 warnings for `skills/reverse-engineering/SKILL.md` and `skills/reverse-engineering/dsl-vm-reverse/SKILL.md`.
- Confirm `scripts/check-no-hardcoded-secrets.sh` exits 0.

## Task 2 — Wire `reverse-engineering` into repository documentation
- Add a `Reverse Engineering` provenance section in `docs/OFFICIAL_REFERENCES.md` naming `https://github.com/zhaoxuya520/reverse-skill`, `https://www.skillsdirectory.com/skills/zhaoxuya520-reverse-engineering`, commit `b972ad0e90f26d8f044828f004da22a4a585da12`, and `MIT` license.
- Add `reverse-engineering/` to the `skills/` tree in `README.md`.
- Add a bullet under `## Reading the Standards` in `AGENTS.md` referencing `skills/reverse-engineering/SKILL.md` with an offline-first reminder not to upload proprietary binaries to public web decompilers.

## Task 3 — Add acceptance tests and verify repository gates
- Add `scripts/tests/ac-059-reverse-engineering-skill.bats` with one `@test` per scenario ID (`AC-059-01` through `AC-059-07`).
- Confirm `scripts/check-orchestration.sh`, `scripts/check-antigravity.sh`, and `make validate-all` exit 0.
