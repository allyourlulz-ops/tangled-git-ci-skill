# tangled-git-ci agent skill

Teaches an agent to authenticate to tangled.org (SSH keys, or HTTPS through the `tangled` CLI
with OAuth or an app password), push, pull, clone and download, and write and run Spindle CI.

Install into a project: copy `skills/tangled-git-ci` to `.agents/skills/` (or `.claude/skills/`).
To list it on skills.sh, push this folder to a public GitHub repo; then
`npx skills add <github-user>/<repo>` installs it.
