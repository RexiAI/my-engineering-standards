# AC-057: Specifier read-only shell permissions

## AC-057-01 — Read-only commands are allowed
Given the frontmatter of `agents/spec-specifier.md`
When `permission.bash` is parsed
Then each of `cat *`, `ls *`, `wc *`, `grep *`, `rg *`, `head *`, `sed -n *`, `git log*`, `git diff*`, `git show*` maps to `allow`
And `"*"` maps to `ask`

## AC-057-02 — Destructive commands are not allowed
Given the frontmatter of `agents/spec-specifier.md`
When `permission.bash` is parsed
Then `"git push*"` maps to `deny`
And no key mapped to `allow` matches `rm`, `git push`, `git commit`, or `sed -i`

## AC-057-03 — Edits stay confined to specs
Given the frontmatter of `agents/spec-specifier.md`
When `permission.edit` is parsed
Then it has exactly two keys: `"specs/**": allow` and `"*": deny`
