# AC-046: Split mode is refused when the verifier is weaker

## AC-046-17 — A weaker verifier refuses split and falls back to solo + scripts
Given `SPEC_IMPLEMENTER_CLASS=standard` and `SPEC_VERIFIER_CLASS=small`
When the resolver runs (on any conformance tier, including `production`)
Then stdout carries `profile=single`, `implements=1`, and
`reason=split-refused-weak-verifier`
And stderr names `standard` and `small` as the two classes
And `45-decisions.md` records `Chosen: single` with the refusal in `Why:`
And it never prints `profile=split` with the weaker verifier

## AC-046-18 — Equal ranks permit split and unknown classes are marked unverified
Given `SPEC_IMPLEMENTER_CLASS=small` and `SPEC_VERIFIER_CLASS=small`
When the resolver runs
Then stdout carries `profile=split`, `implements=2`, and `strength=verified`
Given both classes are `unknown`
Then stdout carries `profile=split`, `implements=2`, and `strength=unverified`
And the two unknown classes are not asserted to be of equal strength — the
strength rule applies only when both classes are known
And no refusal line is printed

## AC-046-19 — An explicit split flag cannot override the strength rule
Given `SPEC_IMPLEMENTER_CLASS=frontier` and `SPEC_VERIFIER_CLASS=small`
When the resolver runs with `--profile split`
Then stdout carries `profile=single` and `implements=1`
And it never prints `profile=split`

## AC-046-20 — An unset verifier cannot check a known implementer
Given `SPEC_IMPLEMENTER_CLASS=standard` and `SPEC_VERIFIER_CLASS` unset
When the resolver runs
Then stdout carries `profile=single` and `reason=split-refused-weak-verifier`
Given `SPEC_IMPLEMENTER_CLASS=frontier` and `SPEC_VERIFIER_CLASS=frontier`
Then an explicit `--profile split` prints `profile=split` and `implements=2`
