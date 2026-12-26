---
name: design-read
description: Read a spec's UI surface and produce specs/NNN-slug/15-design.md — a one-line design read, dial values, global tokens, design-law consequences, and per-task directives the builder can implement. Load conditionally from the specifier when the informal spec names a frontend surface (landing, marketing, portfolio, product UI in a browser, or a redesign); skip cleanly when it does not.
license: See repo root
---

# When to load

Load this skill when the informal spec names a **UI surface**:

- a landing page, marketing page, or portfolio;
- product UI in the browser (forms, tables, navigation, empty states);
- a redesign of any of the above.

Do **not** load it for: pure backend work, CLI tools, dashboards / admin panels /
data tables, native mobile, realtime collaboration UI, or APIs with no visual
surface. For a mixed spec, load it and scope the design directives to the
frontend tasks only.

The specifier owns the decision: when the informal spec names a UI surface it
writes `15-design.md`; when it does not, it records
`Design: skipped (no UI surface)` in `10-tasks.md` and writes no design artifact.

# The design read

Before any directive, state one line — the Design Read — that names the
specific thing being built and the feeling it must produce. Not "a dashboard";
"an operator console that makes a failing deploy obvious in under two seconds."
Everything after is judged against that line.

Then set the three dials explicitly. Never leave the baseline silently:

| Dial | Range | What it controls |
|---|---|---|
| `DESIGN_VARIANCE` | 1-10 | how far the layout departs from a conventional template |
| `MOTION_INTENSITY` | 1-10 | how much motion the surface carries |
| `VISUAL_DENSITY` | 1-10 | how much information sits in one viewport |

Each value carries a one-line reason tied to the read. A marketing page and an
operator console do not share dials.

# Per-task directives

For every frontend task in `10-tasks.md`, produce directives the builder can act
on without re-reading the brief:

- **Layout family** — the named pattern, not a mood.
- **Components** — the design system or named primitives to use.
- **Typography and color tokens** — concrete families, weights, hex values.
- **Motion** — GSAP / Motion spec consistent with `MOTION_INTENSITY`, or static.
- **Accessibility** — contrast, focus order, reduced-motion, dark mode.
- **Anti-patterns** — what this task must specifically avoid.
- **Watch items** — pre-flight risks the builder must check.

Every design law cited must carry a concrete consequence and a way for a
reviewer to verify it. A law named without both is a defect in the artifact. A
deliberate violation states the reason and the compensating control; silence is
not an exclusion. When the repo has Playwright/E2E tests, Fitts's Law touch
targets and responsive layout checks must cite an executable E2E test — not
static CSS inspection alone.

# 15-design.md output contract

Write exactly one file, `specs/NNN-slug/15-design.md`, with these sections:

```markdown
# Design Spec: <slug>

## Design Read
<one line>

## Dial Values
- DESIGN_VARIANCE: N — <reasoning>
- MOTION_INTENSITY: N — <reasoning>
- VISUAL_DENSITY: N — <reasoning>

## Design System / Foundation
<chosen system or aesthetic>

## Global Tokens
- Font / accent / neutral / radius / theme / icon library — one each, locked

## Design Laws
| Task | Law | Applies to | Concrete consequence | How a reviewer checks it |

**Deliberate violations** (reason + compensating control)
**Judged inapplicable for this spec**

## Per-Task Directives
### Task N: <title>
- Layout / Components / Typography / Motion / A11y / Anti-patterns / Watch items

## Out-of-scope tasks
```

No extra sections. No production code, no component files. Do not touch
`00-informal.md`, `10-tasks.md`, or `20-acceptance/`.

# Reference

The full procedure lives at `skills/design-read/references/ux.md`, one level
deep: the opt-in typed-judgment applicability fast-path, the stock applicability
check, the Laws-of-UX core set and its exclusions, the design workflow, the
`design-taste-frontend` skill handoff, and the complete `15-design.md` template.
Read it when the surface is real; the sections above are the contract.

# Validation

- Level 1 (structural): `scripts/check-skills.sh` validates this skill's
  frontmatter, name/directory match, description, and line count.
- Level 1 (dry-run): `scripts/tests/ac-047-design-skill.bats` asserts the load
  condition, the design read and dials, the per-task directives, the
  `15-design.md` contract, and the one-level reference layout.
- A full design run produces `15-design.md` and the specifier's human gate reads
  it; that artifact is the end-to-end check.

# Margin notes

- The specifier's context already contains the informal spec and the tasks; a
  separate UX agent only added a second read of the same context. Folding the
  design read into the specifier keeps one reading of the brief.
- A design-heavy spec may one day warrant its own agent. That is an escape hatch,
  not a current stage: it is added by a later spec, and no such agent file exists
  now. See `docs/spec-pipeline/harness-modes.md`.
- When the typed-judgment fast-path is unconfigured, run the stock applicability
  check and continue; a transport failure is never a blocking outcome.
