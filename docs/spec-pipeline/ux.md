# UX / design read (moved)

Index: `docs/SPEC_PIPELINE.md` §Stages and §Artifact layout. The UX Designer
stage is retired (spec 047). A design task is folded into the
specifier: when the informal spec names a UI surface, the specifier loads
`skills/design-read/SKILL.md` and writes `specs/NNN-slug/15-design.md`; when it
does not, it records `Design: skipped (no UI surface)` in `10-tasks.md` and
writes no design artifact.

- Skill entry point: `skills/design-read/SKILL.md` — load condition, design
  read, dial values, per-task directives, and the `15-design.md` contract.
- Full procedure: `skills/design-read/references/ux.md` — typed-judgment
  fast-path, stock applicability check, Laws of UX, design workflow, template.

This file is a pointer only; it duplicates no procedure. There is no Stage 1.5
agent and no `spec-ux` file.
