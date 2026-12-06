#!/usr/bin/env bash
# Read-only health check for Tangled auth, remotes and workflows. Prints no secrets.
host="${1:-tangled.org}"
ok(){ printf '  [ok]   %s\n' "$*"; }; bad(){ printf '  [warn] %s\n' "$*"; }
echo "Tools"
command -v git >/dev/null && ok "$(git --version)" || bad "git not found"
command -v ssh >/dev/null && ok "ssh present" || bad "ssh not found"
command -v tangled >/dev/null && ok "tangled CLI present" || bad "tangled CLI not installed (only needed for HTTPS push / run / secret)"
echo "SSH auth to $host"
if ! command -v ssh >/dev/null; then bad "skipped: no ssh"; else
out=$(ssh -o BatchMode=yes -o ConnectTimeout=10 -T "git@$host" 2>&1 </dev/null); rc=$?
if echo "$out" | grep -qi "permission denied"; then bad "key refused: add your .pub at https://tangled.org/settings/keys/new"
elif [ $rc -eq 255 ]; then bad "could not connect (rc 255): ${out%%$'\n'*}"
else ok "SSH key accepted"; fi; fi
if command -v tangled >/dev/null; then echo "CLI session"; tangled auth status >/dev/null 2>&1 && ok "signed in (tangled auth status)" || bad "not signed in: tangled auth login <handle>"; fi
if git rev-parse --git-dir >/dev/null 2>&1; then
  echo "Remotes"; git remote -v | awk '{print "  " $1 "  " $2}' | sed -E 's#(https://)[^@/]+@#\1***@#' | sort -u
  if [ -d .tangled/workflows ]; then
    echo "Workflows"
    for f in .tangled/workflows/*.y*ml; do [ -e "$f" ] || continue
      if grep -qE '^workflows:' "$f"; then ok "$f (multi-workflow file; check each entry has engine:)"
      elif grep -qE '^engine:' "$f"; then ok "$f"; else bad "$f has no top-level engine: (required)"; fi
      grep -qiE '(password|token|secret)[A-Z_]*:\s*["'"'"']?[A-Za-z0-9/+_-]{12,}' "$f" && bad "$f may contain a literal secret in environment:, so move it to repo secrets"
    done
  fi
fi
