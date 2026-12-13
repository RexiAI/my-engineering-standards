# AC-046: Capability is declared per machine in gitignored config

## AC-046-05 — The committed example defines exactly two keys with a closed value set
Given `config/capability.local.env.example`
Then it defines `SPEC_IMPLEMENTER_CLASS` exactly once
And it defines `SPEC_VERIFIER_CLASS` exactly once
And no other assignment line defines a capability key
And both values are one of `frontier`, `standard`, `small`, `unknown`
And both committed defaults are `unknown`

## AC-046-06 — The example carries no vendor or model id
Given `config/capability.local.env.example`
When it is searched for `deepseek`, `anthropic`, `openai`, `gemini`, `gpt-`, and
`claude-`
Then no occurrence is found
And no assignment value contains `/`
And every value is an abstract class from the closed set

## AC-046-07 — The real file is gitignored and the env loader overrides the example
Given `config/capability.local.env`
Then `.gitignore` lists it
And `git check-ignore -q config/capability.local.env` exits 0
And `git ls-files config/capability.local.env` prints nothing
Given `templates/.envrc.example`
Then it loads `config/capability.local.env.example` before `config/capability.local.env`
And both loads use `dotenv_if_exists`
Given `scripts/guard-env.sh`
Then `config/capability.local.env` is in its guarded set
And `--staged` mode with `git add -f config/capability.local.env` exits 1 and names the path
And default mode exits 1 when the capability file is tracked
And the committed example stays trackable

## AC-046-08 — The checker validates the contract and fails closed
Given `scripts/check-capability-env.sh`
Then it is executable
And it exits 0 on the committed tree
And it prints `FAIL AC-046-<NN> — <path>: <reason>` for each finding
And it exits 1 when a value is outside the closed set
And it exits 1 when a vendor token is present
And it exits 1 when the real file is tracked
And it exits 2 when a required tool or fixture is missing
And `--self-test` proves each of those failures on fixtures

## AC-046-09 — No agent decides its own class
Given `agents/`, `commands/`, and `.agents/skills/`
When they are searched for `SPEC_IMPLEMENTER_CLASS` and `SPEC_VERIFIER_CLASS`
Then no file references either variable
Given `scripts/resolve-pipeline-mode.sh`
Then it reads both variables from the environment
And it never reads the class from stdin, a prompt, or a tool call
