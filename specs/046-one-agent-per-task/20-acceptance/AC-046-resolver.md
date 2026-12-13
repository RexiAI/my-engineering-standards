# AC-046: The resolver is the single owner of the profile decision

## AC-046-10 — The output contract fixes the agent count
Given `SPEC_IMPLEMENTER_CLASS=frontier` and `SPEC_VERIFIER_CLASS=frontier`
When `scripts/resolve-pipeline-mode.sh <fixture-spec-dir>` runs
Then stdout carries the six required keys `profile=single`, `implements=1`,
`risk=standard`, `human_review=optional`, `strength=verified`, and
`reason=frontier-class`
And every fixture resolves `implements=1` for `single` and `implements=2` for
`split`
And no fixture resolves `implements` above 2

## AC-046-11 — Unknown or undeclared class resolves to split
Given `SPEC_IMPLEMENTER_CLASS` and `SPEC_VERIFIER_CLASS` are unset
When the resolver runs
Then stdout carries `profile=split`, `implements=2`, `strength=unverified`, and
`reason=unknown-class`
And it never resolves to `single` on an unknown class
Given `SPEC_IMPLEMENTER_CLASS=unknown` and `SPEC_VERIFIER_CLASS=unknown`
Then the same `profile=split`, `implements=2`, and `strength=unverified` result
is printed, because the strength rule was never evaluated with two known classes

## AC-046-12 — Fast classes split and frontier stays solo across all tiers (D2)
Given `SPEC_IMPLEMENTER_CLASS=standard` and `SPEC_VERIFIER_CLASS=standard`
When the resolver runs
Then stdout carries `profile=split`, `implements=2`, `strength=verified`, and
`reason=fast-class`
Given `SPEC_IMPLEMENTER_CLASS=small` and `SPEC_VERIFIER_CLASS=small`
Then stdout carries `profile=split`, `implements=2`, and `strength=verified`
Given `SPEC_IMPLEMENTER_CLASS=frontier` and `SPEC_VERIFIER_CLASS=frontier` on an
`mvp` fixture
Then stdout carries `profile=single`, `implements=1`, and `reason=frontier-class`
Given `SPEC_IMPLEMENTER_CLASS=frontier` and `SPEC_VERIFIER_CLASS=frontier` on a
fixture declaring `Conformance tier: production` or `multi-service`
Then stdout still carries `profile=single`, `implements=1`, and
`reason=frontier-class` (extra safety on higher tiers comes from gates and human
review, not agent count)

## AC-046-13 — An explicit flag wins and is recorded as an override
Given `SPEC_IMPLEMENTER_CLASS=standard` and `SPEC_VERIFIER_CLASS=standard`
When the resolver runs with `--profile single`
Then stdout carries `profile=single`, `implements=1`, `reason=override`, and
`human_review=required`
And the new `45-decisions.md` entry's `Why:` carries `override=explicit` and
names the override, never claiming the class decided the result

## AC-046-14 — The decision is logged in the six-line format
Given any successful resolver invocation on a spec folder
Then `specs/NNN-slug/45-decisions.md` gains exactly one entry
And the entry carries `Condition:`, `Options:`, `Chosen:`, `Why:`,
`Reversibility:`, and `At:`
And `Chosen:` is `single` or `split`
And `Why:` names the class read from config and the matching rule id
And `At:` matches `YYYY-MM-DDTHH:MM:SSZ`

## AC-046-15 — A third profile token is refused, never resolved
Given the resolver is invoked with `--profile triple`, `--profile full-chain`,
`--agents 3`, or any profile token outside `single` and `split`
Then it exits 2
And it prints no `profile=` line on stdout
And it writes no `45-decisions.md` entry
And stderr names the rejected token

## AC-046-16 — Legacy tokens remain aliases inside the two-agent ceiling
Given the resolver is invoked with the legacy token `lite`
Then it prints `profile=split` and `implements=2`
Given the resolver is invoked with the legacy token `full`
Then it prints `profile=split` and `implements=2`
And never `profile=single` for either token
And both mappings are pinned in `docs/spec-pipeline/harness-modes.md`
And neither token can select a third build agent
And `scripts/lite-trigger.sh` and `scripts/classify-spec-size.sh` do not exist
