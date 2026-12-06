---
name: tangled-git-ci
description: Push, pull, clone and download files from tangled.org (atproto git hosting), sign in properly over SSH or HTTPS, and write, run and watch Spindle CI/CD pipelines in .tangled/workflows. Use for any task that involves tangled.org, a knot, a spindle, a git@tangled.org remote, or a .tangled/workflows file.
---

# Tangled: git, auth and Spindle CI

Tangled (tangled.org) is git hosting on AT Protocol. Repos live on **knots**
(git servers). CI runs on **spindles**. Accounts are atproto accounts
(for example `alice.bsky.social` or `alice.tngl.sh`).

Sources: tangled.org/docs (quick-start, identifiers, spindles/*), and the
`tangled` CLI README (tangled.org/pipobscure.com/tangled). Checked 2026-12-06.

## Ground rules

1. **Never print, log, commit or echo a secret**: app passwords, push tokens,
   CI secret values, private keys. Pass passwords on stdin only. Do not read
   `~/.config/tangled/accounts.json` or `~/.ssh/id_*` (private keys).
2. **Ask before writing to the network** unless the user asked for that exact
   action: `git push` (above all `--force`), deleting branches or tags,
   `tangled run trigger|cancel|rerun|approve`, `tangled secret set|delete`,
   adding SSH keys, creating or deleting repos.
3. **Never invent credentials or accounts.** Ask the user for their handle. A
   handle from an example or another repo is not theirs.
4. Reads (clone, fetch, view, logs of a public repo) need no sign-in.

## 1. Authentication

Check what already works before setting anything up:

```sh
ssh -T git@tangled.org            # SSH key accepted? (a greeting or "no shell" = auth OK)
tangled auth status --json        # CLI sessions, if the tangled CLI is installed
git remote -v                     # which protocol this checkout uses
```

Pick **one** of the two paths. SSH is the official default; HTTPS needs the
`tangled` CLI as a credential helper.

### A. SSH (default; works on every knot)

1. Use an existing key or make one (ed25519, with a passphrase):
   ```sh
   ssh-keygen -t ed25519 -C "you@example.com" -f ~/.ssh/id_ed25519_tangled
   ```
   Windows PowerShell: `ssh-keygen -t ed25519 -f $env:USERPROFILE\.ssh\id_ed25519_tangled`
2. Show the **public** key only (`.pub`) and have the user paste it at
   **tangled.org → Settings → Keys → Add SSH key** (`https://tangled.org/settings/keys/new`):
   ```sh
   cat ~/.ssh/id_ed25519_tangled.pub
   ```
   Or, if the CLI is signed in and the user agrees: `tangled ssh-key add ~/.ssh/id_ed25519_tangled.pub`
3. Pin the key so the knot doesn't give up on a crowded agent
   (`~/.ssh/config`, Windows `%USERPROFILE%\.ssh\config`):
   ```
   Host tangled.org
       User git
       IdentityFile ~/.ssh/id_ed25519_tangled
       IdentitiesOnly yes
   ```
   For a self-hosted knot, add a block for its hostname. Self-hosted knots
   often listen on **port 2222**: add `Port 2222`, or use
   `ssh://git@knot.example.com:2222/<owner>/<repo>`.
4. Load the key into the agent so the passphrase is asked once:
   macOS/Linux `ssh-add ~/.ssh/id_ed25519_tangled`.
   Windows (admin, once): `Get-Service ssh-agent | Set-Service -StartupType Automatic; Start-Service ssh-agent`, then `ssh-add`.
5. Test: `ssh -T git@tangled.org`.

Remote forms (repos hosted by Tangled use host `tangled.org`):
```
git@tangled.org:<handle>/<repo>
git@tangled.org:did:plc:<ownerdid>/<repo>
git@tangled.org:did:plc:<repodid>          # the repo's own DID never changes, even after renames
```

### B. HTTPS with the `tangled` CLI (no SSH key)

Knots that run knot2 (for example `knot1.tangled.sh`) take HTTPS pushes. Each
push carries a short-lived service-auth token that your PDS signs. The CLI
mints it as a git credential helper. Go knots are SSH-only.

1. Install (needs Node 26.11.1+):
   ```sh
   curl -LO https://github.com/pipobscure/bundles/releases/latest/download/bundle.nzip
   node --experimental-vfs --vfs-load ./bundle.nzip install
   bundle install @pipobscure.com/tangled
   ```
   (An alternative CLI is `tang`: `npm install --global tangled-cli`. Its
   commands differ, so check `tang --help`.)
2. Sign in, asking the user which way:
   - **OAuth** (the user is at this machine's browser): `tangled auth login <handle>`
   - **App password** (agents, SSH sessions, CI). The user makes one in their
     PDS settings (on Bluesky: Settings → Privacy and security → App
     passwords). Pass it on stdin, never as an argument:
     ```sh
     printf '%s' "$TANGLED_APP_PASSWORD" | tangled auth login -p --password-stdin <handle>
     ```
     Windows: `$env:TANGLED_APP_PASSWORD | tangled auth login -p --password-stdin <handle>`
   Sign-ins made before 2026-10-29 lack the push permission; run
   `tangled auth login` again if pushes are refused.
3. Push with the token as a Bearer header. This is the way that worked in practice
   (2026-12-06, knot1.tangled.sh, Windows): the knot refused what the credential helper
   from `tangled auth setup-git` gave git ("Authorization isn't a bearer token or basic
   credential"). Also, git can't run a bare `tangled` when the CLI is a bundle `.nzip`.
   ```sh
   git -c "http.extraHeader=Authorization: Bearer $(tangled auth token --knot knot1.tangled.sh)" push origin HEAD
   ```
   PowerShell, keeping the token out of the screen and history:
   ```powershell
   $t = tangled auth token --knot knot1.tangled.sh 2>$null   # or: node --experimental-vfs --vfs-load "$env:LOCALAPPDATA\bundle\bin\tangled.nzip" auth token ...
   git -c "http.extraHeader=Authorization: Bearer $t" push origin HEAD
   Remove-Variable t
   ```
   Run this only in the user's own terminal or in a tool that keeps the token out of its
   output. Never write the token to a file, and never build a command line an agent can read back.
   `tangled auth setup-git` (the helper) may work on other setups; if a push hangs or gets the
   error above, unset it (`git config --global --unset-all credential.https://<knot>.helper`)
   and use the header. In an existing checkout, `tangled repo remote` rewrites the remotes.
4. Set `GIT_TERMINAL_PROMPT=0` for agent-run pushes, so a credential problem fails fast
   instead of hanging.
5. Several accounts: `tangled auth switch`, or `--as <handle>` per command.

### Auth troubleshooting

| Symptom | Fix |
|---|---|
| `Permission denied (publickey)` | Key not added at Settings → Keys, wrong key offered (add `IdentitiesOnly yes`), or a self-hosted knot needs `Port 2222` |
| SSH works, push still refused | You lack push access: ask the owner to add you as a collaborator, or fork it and open a PR |
| HTTPS asks for a username or password, or the push hangs | Use the Bearer header (step 3). Never type the account password into git |
| `Authorization isn't a bearer token or basic credential` | The knot refused the helper's credential: unset the helper and push with the Bearer header |
| HTTPS 401 after it once worked | Session expired or predates 2026-10-29: run `tangled auth login <handle>` again |
| Push to a Go knot over HTTPS fails | That knot is SSH-only: use path A |
| CI step can't read a secret | Untrusted runs (forks, patch PRs, approved runs) get no secrets, by design |

## 1b. Remote sign-in on the host PC (Cloudflare tunnel + MCP bridge)

Use this when the agent runs somewhere else (a phone app, a cloud agent) and the repo lives on a
PC that exposes a locked-down MCP bridge through a Cloudflare tunnel (for example mixdecks-bridge
1.13.2+, tool `tangled_auth`; it also finds a pipobscure `tangled.nzip`). The sign-in still happens **on the PC, in front of its owner**:

1. `tangled_auth {action:"status"}`: is the CLI signed in? Does `ssh -T git@tangled.org` pass? Is there a public key?
2. Not signed in? Ask the user for their handle (never guess it), then
   `tangled_auth {action:"login", handle:"<handle>", method:"oauth"}`.
   The bridge shows its own confirm dialog on the desktop. On OK, a console runs
   `tangled auth login`, the PC's browser opens, and the user approves at their PDS.
   For `method:"app_password"`, the user types the app password **into that console**.
   Never ask for it in chat, and never pass it through any tool argument.
3. Poll `tangled_auth_result {waitSec:50}` until it shows `window_closed`, then run status:
   `cli` lists the handle with `active: true` and `ok: true`. `declined` means they pressed
   Cancel **or** the dialog went unanswered for 5 minutes. Only one operation runs at a time,
   and pausing the bridge doesn't end one, so wait out the 5 minutes before you retry.
   **No dialog appears?** (mixdecks-bridge 1.13.1 and earlier start the dialog hidden; fixed in 1.13.2.) Skip it:
   have the user open a new PowerShell and run the CLI themselves, then confirm with status:
   `node --experimental-vfs --vfs-load "$env:LOCALAPPDATA\bundle\bin\tangled.nzip" auth login <handle>`
   (or plain `tangled auth login <handle>` when `tangled` is on PATH).
4. For HTTPS pushes (bridge 1.13.2+): `tangled_auth {action:"push", repo:"<folder under C:\\MixDecks>"}`.
   The dialog shows the repo, branch, latest commit and origin. On OK the bridge passes the token to
   git only in environment variables, and only to an https origin on tangled.org, tangled.sh or the knot.
5. Prefer SSH? `tangled_auth {action:"ssh_key"}` makes the key in a console (the user picks the
   passphrase), copies the **public** key to the clipboard, and opens
   tangled.org/settings/keys/new for them to paste and press Add. Then re-run status until
   `ssh.auth` is `accepted`.
6. Tell the user what to do on their screen in one line. The bridge can't click for them.
7. If the bridge window stops printing, it is usually stuck in console Select mode (its title
   starts with "Select"). Pressing Esc there resumes the log; the server keeps answering either way.

Rules: the tunnel URL and bridge token are secrets too. Never print them. If the bridge is
paused or unreachable, say so and stop; don't fall back to asking for credentials in chat.

## 2. Push, pull, clone, download

```sh
# clone (anonymous HTTPS works for public repos)
git clone https://tangled.org/<handle>/<repo>
git clone git@tangled.org:<handle>/<repo>          # SSH
tangled repo clone <handle>/<repo>                 # CLI: sets up push auth too

# new repo: create it at https://tangled.org/repo/new (or `tangled repo create <name>`), then
git remote add origin git@tangled.org:<handle>/<repo>
git push -u origin main

# move an existing repo
git remote set-url origin git@tangled.org:<handle>/<repo>
git push origin --all && git push origin --tags

# everyday
git pull --rebase && git push
git push -o skip-ci                                # push without starting CI
git push -o verbose-ci                             # also show skipped workflows
```

Download without cloning:
```sh
tangled repo archive <handle>/<repo> -o snapshot.tar.gz     # whole tree snapshot
tangled release download <tag> -R <handle>/<repo> -D dist/  # release files
tangled release upload <tag> file.zip                       # attach (annotated tags only; asks first)
git archive --remote=git@tangled.org:<handle>/<repo> HEAD path/to/file | tar -x   # only if the knot allows upload-archive; else clone --depth 1
```
For one file from a public repo, open it on tangled.org and use **Open raw
file**, or clone with `--depth 1`.

## 3. Spindle CI/CD

Workflows are YAML files in `.tangled/workflows/` at the repo root. On a push,
the knot tells the repo's spindle. The spindle reads the workflows at that
commit and runs each whose `when` matches. One event makes one pipeline. Each
matching workflow runs in parallel, steps run in order, and the first
non-zero step fails the workflow.

Turn CI on: repo **Settings → Pipelines → choose a spindle** (Tangled's hosted
one or your own), or `tangled repo edit --spindle spindle.tangled.network`.

### Minimal workflow

```yaml
# .tangled/workflows/ci.yml
when:
  - event: [push, manual]
    branch: [main]
  - event: pull_request
    branch: [main]
engine: nixery              # required: nixery | microvm | namespace
dependencies:
  nixpkgs: [cargo, rustc, gcc]
steps:
  - name: test
    command: cargo test --locked
```

### Fields that matter

- `when`: a list, and any entry can match. `event`: `push`, `pull_request`,
  `manual`, `schedule`. A `push` needs `branch` or `tag` (globs, `*` and `**`).
  `paths` limits it to changed files. PR `types`: opened, reopened, synchronize,
  closed, merged. `schedule` takes `cron` (5 fields, `H` allowed) and
  `timezone` (default UTC).
- `engine` (**required**):
  - `nixery`: a fresh container per step. Only `/tangled/workspace` persists.
    `dependencies` is a map from registry to packages (`nixpkgs: [go]`).
  - `microvm`: one VM for the whole workflow. `image: nixos` (or `alpine`,
    `almalinux10`). `dependencies` is a flat list (`[go, "unstable#zig"]`).
    `services` and `virtualisation` (for example `docker: true`) are allowed.
    Steps run in `/workspace/repo`.
  - `namespace`: your own Namespace.so workspace (Linux or macOS). It needs a
    trust relationship set up first.
- `clone`: `skip`, `depth` (default 1), `submodules` (default true), `tags`.
- `environment` (workflow or step level). **No secrets here**: anyone who can
  read the repo can see them.
- `cache`: `key` (required), `paths` (required), `hash: [lockfile]`,
  `fallback`, `when: on-success|always`.
- `audience`: mints an OIDC `TANGLED_ID_TOKEN`, so no long-lived cloud keys are needed.
- Several workflows in one file: a top-level `workflows:` map.
- Unknown keys are rejected, and `git push` prints workflow errors.
- Default timeout is **5 minutes** per workflow on the hosted spindle,
  queueing included. Keep jobs small, or use your own spindle for long builds.

Built-in env: `CI`, `TANGLED_SHA`, `TANGLED_REF`, `TANGLED_REF_NAME`,
`TANGLED_REF_TYPE`, `TANGLED_REPO_NAME`, `TANGLED_REPO_URL`,
`TANGLED_PIPELINE_KIND`, PR vars `TANGLED_PR_*`, and manual inputs `TANGLED_INPUT_<KEY>`.

### Secrets (CI authentication)

- Add them at repo **Settings → Pipelines → Secrets → Add secret**, or with
  `tangled secret set NAME` (the CLI prompts for the value; never put it in argv).
- Every secret is an env var in every step of trusted runs. Values are masked
  as `***`, but masking is a safety net, not a guarantee.
- Fork PRs, patch PRs, approved runs and manual runs of forks get **no**
  secrets, caches or OIDC token.
- Push access means secret access. Secrets don't move with a spindle change.
- To push or publish **from** CI as an account, store `TANGLED_HANDLE` and
  `TANGLED_APP_PASSWORD` as secrets, then sign in inside the step:
  ```yaml
  steps:
    - name: publish
      command: |
        printf '%s' "$TANGLED_APP_PASSWORD" | tangled auth login -p --password-stdin "$TANGLED_HANDLE"
        tangled release upload "$TANGLED_REF_NAME" dist/app.zip
  ```

### Run and watch pipelines

```sh
tangled run list -R <handle>/<repo> --json
tangled run watch [<id>]          # exits 0 only on success
tangled run logs [<id>]           # streams until done
tangled run trigger -R <handle>/<repo> -r main      # manual run (ask first)
tangled run cancel <id> | rerun <id> | approve <id> # ask first
tangled pr checks <n> -R <handle>/<repo>            # exit 1 if CI failed
```
Without the CLI, use the repo's **Pipelines** tab on tangled.org.

## Helper script

`scripts/tangled-doctor.sh` (bash) and `scripts/tangled-doctor.ps1`
(PowerShell) are read-only. They check git, ssh, the SSH auth to tangled.org,
the CLI session, this checkout's remotes, and lint `.tangled/workflows/*.yml`
for a missing `engine`. They print no secrets.
