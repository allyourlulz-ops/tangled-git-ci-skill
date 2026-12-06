# Read-only health check for Tangled auth, remotes and workflows. Prints no secrets.
param([string]$KnotHost = 'tangled.org')
function Ok($m){ Write-Host "  [ok]   $m" }; function Warn($m){ Write-Host "  [warn] $m" -ForegroundColor Yellow }
Write-Host 'Tools'
if (Get-Command git -EA SilentlyContinue) { Ok (git --version) } else { Warn 'git not found' }
if (Get-Command ssh -EA SilentlyContinue) { Ok 'ssh present' } else { Warn 'ssh not found (Settings > Optional features > OpenSSH Client)' }
$hasCli = [bool](Get-Command tangled -EA SilentlyContinue)
if ($hasCli) { Ok 'tangled CLI present' } else { Warn 'tangled CLI not installed (only needed for HTTPS push / run / secret)' }
Write-Host "SSH auth to $KnotHost"
if (-not (Get-Command ssh -EA SilentlyContinue)) { Warn 'skipped: no ssh' } else {
$out = (ssh -o BatchMode=yes -o ConnectTimeout=10 -T "git@$KnotHost" 2>&1 | Out-String); $rc = $LASTEXITCODE
if ($out -match 'Permission denied') { Warn 'key refused: add your .pub at https://tangled.org/settings/keys/new' }
elseif ($rc -eq 255) { Warn "could not connect (rc 255): $(($out -split "`n")[0])" } else { Ok 'SSH key accepted' } }
if ($hasCli) { Write-Host 'CLI session'; tangled auth status *> $null; if ($LASTEXITCODE -eq 0) { Ok 'signed in' } else { Warn 'not signed in: tangled auth login <handle>' } }
git rev-parse --git-dir *> $null
if ($LASTEXITCODE -eq 0) {
  Write-Host 'Remotes'; git remote -v | ForEach-Object { ($_ -replace '(https://)[^@/]+@','$1***@' -split '\s+')[0..1] -join '  ' } | Sort-Object -Unique | ForEach-Object { "  $_" }
  if (Test-Path .tangled/workflows) { Write-Host 'Workflows'
    Get-ChildItem .tangled/workflows -Include *.yml,*.yaml -File -Recurse | ForEach-Object {
      $t = Get-Content -Raw $_.FullName; $n = ".tangled/workflows/$($_.Name)"
      if ($t -match '(?m)^workflows:') { Ok "$n (multi-workflow file; check each entry has engine:)" }
      elseif ($t -match '(?m)^engine:') { Ok $n } else { Warn "$n has no top-level engine: (required)" }
      if ($t -match '(?i)(password|token|secret)[A-Z_]*:\s*["'']?[A-Za-z0-9/+_-]{12,}') { Warn "$n may contain a literal secret in environment:, so move it to repo secrets" } } }
}
