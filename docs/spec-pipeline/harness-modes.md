# Harness modes (pipeline profiles)

`docs/SPEC_PIPELINE.md §Lite mode` is the index entry; this file owns the
profile rules. The only implementation is
`scripts/resolve-pipeline-mode.sh`. No command, agent, or skill re-implements a
class-to-profile mapping.

## Profiles

A run resolves to exactly one of two profiles:

| Profile | Implementing agents | `implements` |
|---|---|---|
| `single` | one builder plus scripted gates | `1` |
| `split` | one builder plus one independent verifier | `2` |

There is no third build agent. A request for one is refused, not resolved.

**Design escape hatch.** A design task may have its own agent only when design
*is* the spec's own task. Such an agent is added by a later spec; no such agent
file exists now, and the current design surface is the conditional
`skills/design-read/SKILL.md` loaded by `spec-specifier`.

## Capability classes

Capability is declared per machine in gitignored config, never self-assessed
by an agent. The closed set and fixed order are:

`frontier (3) > standard (2) > small (1) > unknown (0)`

`SPEC_IMPLEMENTER_CLASS` and `SPEC_VERIFIER_CLASS` are read from the
environment. Unset or unrecognised values read as `unknown`; the resolver never
assumes the stronger class.

## Output contract

A successful invocation prints six key/value lines on stdout:

```
profile=<single|split>
implements=<1|2>
risk=<standard|high>
human_review=<required|optional>
strength=<verified|unverified>
reason=<rule-id>
```

When `risk=high` it adds
`required_gates=check-no-hardcoded-secrets.sh,check-code-principles.sh,check-scenario-traceability.sh,run-mutation.sh`.

`reason` is one of `override`, `unknown-class`, `fast-class`,
`frontier-class`, or `split-refused-weak-verifier`. A high-risk run keeps the
rule id that decided the profile and marks risk separately.

## Ordered rules

First match wins:

1. **Explicit flag.** `--profile single|split` (or `--agents 1|2`, or a bare
   `single`/`split` token) is recorded as an override and is never silent. An
   explicit `single` forces `human_review=required`.
2. **High risk.** High risk adds deterministic gates and
   `human_review=required`; it never adds agents, so rules 3-5 still decide the
   agent count.
3. **Unknown or undeclared class.** Resolves to `split` with
   `strength=unverified` and `reason=unknown-class`. An unknown class is never
   asserted equal to another.
4. **`standard`/`small`.** Resolves to `split` with `reason=fast-class` when
   the split strength rule permits it.
5. **`frontier`.** Resolves to `single` on every conformance tier, including
   `production` and `multi-service` (Decision D2). Extra safety on higher tiers
   comes from deterministic gates and human review, not from adding agents.
6. **A third agent.** Refused with exit 2, never resolved.

## Split strength rule

Split is permitted only when `rank(verifier) >= rank(implementer)` for two
known classes. Equal known ranks permit split (`strength=verified`); a weaker
or unset verifier refuses it and falls back to `single` plus scripts with
`reason=split-refused-weak-verifier`. The refusal applies to an explicit
`--profile split` too: the flag cannot override the strength rule. When both
classes are unknown, split is allowed and recorded as `strength=unverified`
because the strength rule was never evaluated with two known classes.

## High risk

`scripts/detect-risk-profile.sh <spec-dir>` sets risk from a declared
`Risk: high` line or a path matched by `config/risk-paths.txt`.
`scripts/detect-risk-profile.sh --diff <base>` reads
`git diff --name-only <base>...HEAD`. High risk adds the four gates above and
mandatory human review; it never changes `implements`.

## Legacy aliases

`lite` and `full` remain accepted tokens and both map to `split` with
`implements=2`. Neither token can select a third build agent, and neither
resolves to `single`. The aliases exist only for compatibility with older
commands.

## Decision log

Every successful invocation appends exactly one six-line entry to
`specs/NNN-slug/45-decisions.md` (`Condition:`, `Options:`, `Chosen:`, `Why:`,
`Reversibility:`, `At:`) through `scripts/autopilot-decisions.sh`. `Why:` names
the class read from config and the matching rule id; an override also carries
`override=explicit`.

## Exit codes

| Code | Meaning |
|---|---|
| `0` | A profile was resolved and recorded |
| `2` | Usage error, missing spec folder, or an invalid/conflicting profile token |

An invalid token prints no `profile=` line and writes no decision entry; stderr
names the rejected token.
