# AC-059-01: Vendor reverse-engineering skill

## AC-059-01 — Vendored skill files and MIT license are present
Given the repository root
When inspecting `skills/reverse-engineering/`
Then `SKILL.md`, `LICENSE`, `dsl-vm-reverse/SKILL.md`, and `references/re-agent-workflow.md` exist and are non-empty
And `LICENSE` contains `MIT License`

## AC-059-02 — No executable files, symlinks, or UTF-8 BOM under vendored skill
Given `skills/reverse-engineering/`
When checking file permissions, symlinks, and byte-order marks
Then zero symlinks and zero executable files exist under `skills/reverse-engineering/`
And `skills/reverse-engineering/tools-advanced.md` does not start with a UTF-8 BOM (`0xEF 0xBB 0xBF`)

## AC-059-03 — Skill validation and secrets gates pass
Given `skills/reverse-engineering/` is vendored
When running `scripts/check-skills.sh` and `scripts/check-no-hardcoded-secrets.sh`
Then both scripts exit 0
