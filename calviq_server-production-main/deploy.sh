#!/usr/bin/env bash
# Calviq backend — safe deploy on the Ubuntu server (run inside this repository).
#
#   ./deploy.sh                 deploy the latest commit of the current branch
#   ./deploy.sh main            switch to / deploy branch "main"
#   ./deploy.sh --check         only run the pre-flight checks, change nothing
#
# FIRST deploy (the server's current code has no deploy.sh yet):
#   git fetch origin
#   git show origin/release/redis-offline-sync:deploy.sh > /tmp/deploy.sh
#   bash /tmp/deploy.sh --dir "$PWD" --check
#   bash /tmp/deploy.sh --dir "$PWD" release/redis-offline-sync
#
# Process manager: pm2 (auto-detected by this folder) or systemd. Override with
#   PM2_APP=<name or id>   or   SYSTEMD_SERVICE=<unit name>
#
# What it does, in order (stops at the first problem, before touching anything):
#   1. pre-flight: node ≥ 18, npm, git clean, required settings present — DB_HOST,
#      DB_PORT, DB_NAME, DB_USER, DB_PASSWORD, JWT_SECRET_KEY — in .env OR in the
#      running app's environment (pm2 / systemd). The new code has NO built-in
#      database fallback and refuses to start without them.
#   2. backs up .env, firebase-service-account.json and the current commit to
#      .deploy-backup/<time>/ (both files are no longer tracked by git: a pull
#      would otherwise delete them from this server).
#   3. git fetch + checkout + fast-forward pull, restores the backed-up files.
#   4. npm ci --omit=dev (node_modules is no longer in git), syntax check.
#   5. restarts the app, waits for GET /api/health → 200 with db: true.
#   6. if the health check fails: automatic rollback to the previous commit
#      (files restored, packages reinstalled, restarted, health re-checked).
set -euo pipefail

TARGET_BRANCH=""
CHECK_ONLY=0
DIR="$(dirname "$0")"
while (( $# )); do
  case "$1" in
    --check) CHECK_ONLY=1 ;;
    --dir) shift; DIR="${1:?--dir needs a path}" ;;   # first deploy: run a copy against the app folder
    -h|--help) sed -n '2,26p' "$0"; exit 0 ;;
    *) TARGET_BRANCH="$1" ;;
  esac
  shift
done
cd "$DIR"
APP_DIR="$(pwd)"
[[ -f server.js && -d .git ]] || { echo "✖ $APP_DIR is not the backend checkout (no server.js / .git) — use --dir <path>" >&2; exit 1; }

say()  { printf '\033[1;36m▶ %s\033[0m\n' "$*"; }
ok()   { printf '\033[1;32m✔ %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m⚠ %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31m✖ %s\033[0m\n' "$*" >&2; exit 1; }

REQUIRED=(DB_HOST DB_PORT DB_NAME DB_USER DB_PASSWORD JWT_SECRET_KEY)
SECRET_FILES=(.env firebase-service-account.json)

# ── process manager ──────────────────────────────────────────────────────────
PM=""; PM_ID=""
detect_pm() {
  if [[ -n "${SYSTEMD_SERVICE:-}" ]]; then PM=systemd; PM_ID="$SYSTEMD_SERVICE"; return; fi
  if [[ -n "${PM2_APP:-}" ]]; then PM=pm2; PM_ID="$PM2_APP"; return; fi
  if command -v pm2 >/dev/null 2>&1; then
    # match the pm2 app whose working directory is this folder (real paths: symlinks resolved)
    PM_ID="$(pm2 jlist 2>/dev/null | node -e '
      const fs=require("fs");const real=p=>{try{return fs.realpathSync(p)}catch(_){return String(p).replace(/[\\/]+$/,"")}};
      let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{try{
        const me=real(process.argv[1]);
        const a=JSON.parse(s).find(p=>p.pm2_env&&p.pm2_env.pm_cwd&&real(p.pm2_env.pm_cwd)===me);
        if(a)process.stdout.write(String(a.pm_id))}catch(_){}})' "$APP_DIR" || true)"
    [[ -n "$PM_ID" ]] && { PM=pm2; return; }
  fi
  die "Could not find how the app runs. Set PM2_APP=<name|id> or SYSTEMD_SERVICE=<unit> and run again."
}

# value of KEY: .env first, then the running app's environment
app_env_dump() {
  case "$PM" in
    pm2) pm2 env "$PM_ID" 2>/dev/null | sed -E 's/^([A-Z0-9_]+): (.*)$/\1=\2/' || true ;;
    systemd) systemctl show "$PM_ID" -p Environment --value 2>/dev/null | tr ' ' '\n' || true ;;
  esac
}
has_setting() {
  local k="$1"
  grep -qE "^${k}=.+" .env 2>/dev/null && return 0
  grep -qE "^${k}=.+" <<<"$RUNNING_ENV" && return 0
  return 1
}
setting() { # print a non-secret setting (PORT, REDIS_ENABLED, ...)
  # tolerant like dotenv: Windows line endings (\r), quotes, spaces, trailing "# comment"
  local k="$1" v
  v="$(grep -E "^\s*${k}\s*=" .env 2>/dev/null | tail -1 | cut -d= -f2- || true)"
  [[ -z "$v" ]] && v="$(grep -E "^${k}=" <<<"$RUNNING_ENV" | tail -1 | cut -d= -f2- || true)"
  v="$(printf '%s' "$v" | tr -d '\r"'"'" | sed -E 's/[[:space:]]+#.*$//; s/^[[:space:]]+//; s/[[:space:]]+$//')"
  printf '%s' "$v"
}
app_port() { local p; p="$(setting PORT)"; [[ "$p" =~ ^[0-9]+$ ]] || p=3000; printf '%s' "$p"; }

restart_app() {
  case "$PM" in
    # plain restart keeps the app's stored pm2 environment (no --update-env)
    pm2) pm2 restart "$PM_ID" >/dev/null && pm2 save >/dev/null 2>&1 || true ;;
    systemd) sudo systemctl restart "$PM_ID" ;;
  esac
}

health() { # wait up to 90 s for /api/health → 200 and db:true
  local port body="" code=""; port="$(app_port)"
  for _ in $(seq 1 45); do
    body="$(curl -s -m 5 -w '\n%{http_code}' "http://127.0.0.1:${port}/api/health" || true)"
    code="$(tail -1 <<<"$body")"
    if [[ "$code" == "200" ]] && grep -q '"db":true' <<<"$body"; then
      ok "health (port $port): $(head -1 <<<"$body")"; return 0
    fi
    sleep 2
  done
  warn "health check failed on http://127.0.0.1:${port}/api/health — HTTP ${code:-none}: $(head -1 <<<"${body}" | cut -c1-200)"
  [[ "$code" == "503" ]] && warn "503 = the app runs but cannot reach the database (check DB_* in .env)"
  [[ "$code" == "000" || -z "$code" ]] && warn "no answer on port $port — is PORT in .env the port this app listens on? (pm2 logs $PM_ID)"
  return 1
}

responds() { # the previous (older) code has no /api/health: any HTTP answer counts
  local port code=""; port="$(app_port)"
  for _ in $(seq 1 45); do
    code="$(curl -s -m 5 -o /dev/null -w '%{http_code}' "http://127.0.0.1:${port}/api/health" || true)"
    [[ "$code" != "000" && -n "$code" ]] && { ok "server answers on port $port (HTTP $code)"; return 0; }
    sleep 2
  done
  warn "no answer on port $port"
  return 1
}

install_packages() {
  say "installing packages (npm ci --omit=dev)"
  npm ci --omit=dev --no-audit --no-fund >/dev/null || { warn "npm ci failed — trying npm install"; npm install --omit=dev --no-audit --no-fund >/dev/null; }
  ok "packages installed"
}

# ── 1. pre-flight ────────────────────────────────────────────────────────────
say "pre-flight checks in $APP_DIR"
command -v git  >/dev/null || die "git is not installed"
command -v node >/dev/null || die "node is not installed"
command -v npm  >/dev/null || die "npm is not installed"
command -v curl >/dev/null || die "curl is not installed"
NODE_MAJOR="$(node -p 'process.versions.node.split(".")[0]')"
(( NODE_MAJOR >= 18 )) || die "node $(node -v) is too old — need 18 or newer (20 LTS recommended)"
ok "node $(node -v), npm $(npm -v)"
detect_pm
ok "app runs under $PM ($PM_ID)"
RUNNING_ENV="$(app_env_dump)"

missing=()
for k in "${REQUIRED[@]}"; do has_setting "$k" || missing+=("$k"); done
if (( ${#missing[@]} )); then
  die "missing settings: ${missing[*]}
   The new code has no built-in database fallback. The OLD code silently used the
   old Supabase database when DB_* were not set — check which database production
   really uses, put its DB_* values into .env (see .env.example), then run again."
fi
ok "required settings present (DB_*, JWT_SECRET_KEY)"
[[ "$(setting REDIS_ENABLED)" == "true" ]] && { has_setting REDIS_HOST || die "REDIS_ENABLED=true but REDIS_HOST is missing"; }
ok "REDIS_ENABLED=$(setting REDIS_ENABLED || true) MILK_SUMMARY=$(setting MILK_SUMMARY || true) MILK_PARTITIONING=$(setting MILK_PARTITIONING || true)"

if [[ -n "$(git status --porcelain --untracked-files=no | grep -vE ' (\.env|firebase-service-account\.json)$' | grep -v ' node_modules/' || true)" ]]; then
  git status --short --untracked-files=no | grep -v ' node_modules/' | head -20
  die "this checkout has local code changes (above) — commit or stash them first"
fi
ok "no local code changes"

if (( CHECK_ONLY )); then ok "pre-flight passed (--check: nothing changed)"; exit 0; fi

# ── 2. backup ────────────────────────────────────────────────────────────────
PREV_COMMIT="$(git rev-parse HEAD)"
BACKUP=".deploy-backup/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP"
for f in "${SECRET_FILES[@]}"; do [[ -f "$f" ]] && cp -p "$f" "$BACKUP/"; done
echo "$PREV_COMMIT" > "$BACKUP/previous-commit"
# the running app's exact packages (incl. anything installed by hand): moved aside
# (instant, no extra disk) so a rollback restores them as they were — no reinstall
[[ -d node_modules ]] && mv node_modules "$BACKUP/node_modules"
chmod 700 .deploy-backup "$BACKUP"
ok "backup: $BACKUP (previous commit ${PREV_COMMIT:0:7}, .env, firebase key, node_modules)"

restore_secrets() { for f in "${SECRET_FILES[@]}"; do [[ -f "$BACKUP/$f" ]] && cp -p "$BACKUP/$f" "$f"; done; chmod 600 .env 2>/dev/null || true; }

# Safety net: whatever happens from here (error, Ctrl+C, closed SSH session), the
# server's own .env / firebase key are put back — git checkout may have replaced or
# deleted them. If node_modules was moved aside and not replaced, it is put back too.
on_exit() {
  local code=$?
  restore_secrets
  if [[ ! -d node_modules && -d "$BACKUP/node_modules" ]]; then mv "$BACKUP/node_modules" node_modules; fi
  if (( code != 0 )); then
    warn "deploy did not finish (exit $code). Secrets restored. Backup: $BACKUP (previous commit ${PREV_COMMIT:0:7})"
    warn "to go back by hand: git checkout -f ${PREV_COMMIT:0:7} && rm -rf node_modules && mv $BACKUP/node_modules node_modules (if present) && restart"
  fi
}
trap on_exit EXIT
trap 'exit 130' INT TERM HUP

rollback() {
  warn "ROLLING BACK to ${PREV_COMMIT:0:7}"
  git checkout -q -f "$PREV_COMMIT"
  restore_secrets
  if [[ -d "$BACKUP/node_modules" ]]; then
    rm -rf node_modules && mv "$BACKUP/node_modules" node_modules && ok "previous node_modules restored"
  else
    install_packages || true
  fi
  restart_app
  if responds; then warn "rolled back — the previous version is running again (detached at ${PREV_COMMIT:0:7}; 'git checkout <branch>' later)"; else die "rollback did not come up healthy — check: pm2 logs / journalctl"; fi
  exit 1
}

# ── 3. update code ───────────────────────────────────────────────────────────
say "updating code"
git fetch --prune origin
BRANCH="${TARGET_BRANCH:-$(git rev-parse --abbrev-ref HEAD)}"
[[ "$BRANCH" == "HEAD" ]] && die "detached HEAD — pass a branch: ./deploy.sh main"
# tracked .env / firebase json / node_modules are removed by the new commit: let git do that,
# the secrets are restored from the backup right after
git checkout -q -f "$BRANCH"
git reset -q --hard "origin/$BRANCH"
restore_secrets
NEW_COMMIT="$(git rev-parse HEAD)"
ok "code: ${PREV_COMMIT:0:7} → ${NEW_COMMIT:0:7} ($BRANCH)"

# ── 4. packages + syntax ─────────────────────────────────────────────────────
install_packages || rollback
node --check server.js || rollback
ok "server.js syntax ok"

# ── 5. restart + health ──────────────────────────────────────────────────────
say "restarting ($PM $PM_ID) — first start runs the database migrations; this can take a minute"
restart_app
health || rollback

if [[ "$(setting MILK_SUMMARY)" == "on" ]]; then
  say "milk summary status"
  node migrations/2026-11-27_milk_daily_summary.js --status 2>/dev/null | tail -20 || warn "status check failed (see output above)"
fi
# keep the 3 most recent backups (each holds a full node_modules)
ls -1d .deploy-backup/*/ 2>/dev/null | sort | head -n -3 | xargs -r rm -rf
ok "deployed ${NEW_COMMIT:0:7}. Backup of the previous state: $BACKUP"
echo "   Next: watch 'pm2 logs' (or journalctl) for a while; turn on REDIS_ENABLED=true when ready (docs/PRODUCTION_DEPLOYMENT.md)."
