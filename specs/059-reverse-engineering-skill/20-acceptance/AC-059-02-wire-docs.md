# AC-059-02: Wire reverse-engineering into docs

## AC-059-04 — Upstream provenance is recorded in OFFICIAL_REFERENCES.md
Given `docs/OFFICIAL_REFERENCES.md`
When searching for the `reverse-engineering` reference entry
Then it cites `https://github.com/zhaoxuya520/reverse-skill`, `b972ad0e90f26d8f044828f004da22a4a585da12`, `https://www.skillsdirectory.com/skills/zhaoxuya520-reverse-engineering`, and `MIT`

## AC-059-05 — README.md and AGENTS.md reference the skill
Given `README.md` and `AGENTS.md`
When inspecting the `skills/` tree in `README.md` and `## Reading the Standards` in `AGENTS.md`
Then `README.md` lists `reverse-engineering/`
And `AGENTS.md` references `skills/reverse-engineering/SKILL.md`
