# AC-047: UX folds into a design skill loaded by the specifier

## AC-047-20 — The design skill is a valid skill
Given `skills/design-read/SKILL.md`
Then its `name` is `design-read` and matches the directory
And its `description` states what it does and when to load it
And the body is under 500 lines
And it carries a `# Validation` section
And it carries a `# Margin notes` section
And `bash scripts/check-skills.sh` exits 0

## AC-047-21 — The skill carries the design read and the artifact contract
Given `skills/design-read/SKILL.md`
Then it states the load condition: the informal spec names a UI surface
And it covers the design read and dial values
And it covers per-task directives
And it defines the `15-design.md` output contract
And its detail lives in `skills/design-read/references/ux.md` at one level deep
And `docs/spec-pipeline/ux.md` points at the skill instead of duplicating it

## AC-047-22 — The specifier loads it conditionally and skips cleanly
Given `agents/spec-specifier.md`
Then it names `skills/design-read/SKILL.md` as conditionally loaded
Given an informal spec that names a UI surface
When the specifier runs
Then it writes `15-design.md`
Given an informal spec with no UI surface
Then it writes no design artifact
And it records `Design: skipped (no UI surface)` in `10-tasks.md`

## AC-047-23 — No Stage 1.5 agent remains and the escape hatch is documented
Given `docs/SPEC_PIPELINE.md`, `commands/spec.md`, and
`.agents/skills/spec/SKILL.md`
Then none lists a Stage 1.5 agent
And none names `spec-ux`
Given `docs/spec-pipeline/harness-modes.md`
Then it states that a design task may have its own agent only when design is the
spec's own task
And it states that such an agent is added by a later spec
And no such agent file exists in `agents/`
