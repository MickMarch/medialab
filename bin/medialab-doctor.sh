#!/usr/bin/env bash
# Is the stack up? One read-only table covering every layer:
#   Docker engine, each compose service (built and third-party), host Jellyfin,
#   the containerized qBittorrent WebUI, the gateway's aggregated health
#   including the VPN binding, and whether the bot is logged in. Exits non-zero
#   if any row fails. Starts nothing; that is what autostart is for.
#
# Endpoints default to the published ports; override with env vars when the
# layout differs:
#   QB_URL (default http://127.0.0.1:<QBT_WEBUI_PORT from .env, else 8090>)
#   JELLYFIN_URL (default http://127.0.0.1:8096)
#   GATEWAY_URL (default http://127.0.0.1:8000)   WEB_URL (default http://127.0.0.1:8081)
set -uo pipefail

# shellcheck source=lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

QBT_WEBUI_PORT_DEFAULT=8090
qbt_webui_port="$(grep -E '^QBT_WEBUI_PORT=' "${REPO_ROOT}/.env" 2>/dev/null | cut -d= -f2- | tr -d '"\r')"
QB_URL="${QB_URL:-http://127.0.0.1:${qbt_webui_port:-${QBT_WEBUI_PORT_DEFAULT}}}"
JELLYFIN_URL="${JELLYFIN_URL:-http://127.0.0.1:8096}"
GATEWAY_URL="${GATEWAY_URL:-http://127.0.0.1:8000}"
WEB_URL="${WEB_URL:-http://127.0.0.1:8081}"
BOT_SERVICE="medialab-bot"
CURL_TIMEOUT_SECONDS=5
LEFTOVERS_TIMEOUT_SECONDS=30
# qBittorrent answers 403 to unauthenticated API calls; that still proves it is up.
QB_UP_STATUSES="200 401 403"

status=0
row() { # ok|FAIL name detail
  printf '%-4s %-28s %s\n' "$1" "$2" "$3"
  [ "$1" = "FAIL" ] && status=1
}
http_code() { curl -s -o /dev/null -m "${CURL_TIMEOUT_SECONDS}" -w '%{http_code}' "$1" 2>/dev/null || echo 000; }
http_body() { curl -s -m "${CURL_TIMEOUT_SECONDS}" "$1" 2>/dev/null; }

printf '%-4s %-28s %s\n' "" CHECK DETAIL
printf '%-4s %-28s %s\n' "" ----- ------

# 1. Docker engine
if docker info --format '{{.ServerVersion}}' >/dev/null 2>&1; then
  row ok "docker engine" "$(docker info --format '{{.ServerVersion}}' 2>/dev/null)"
else
  row FAIL "docker engine" "docker info failed; is Docker Desktop running?"
fi

# 2. Compose services
compose_json="$(docker compose --project-directory "${REPO_ROOT}" ps --all --format json 2>/dev/null || true)"
while IFS= read -r svc; do
  state="$(printf '%s\n' "${compose_json}" | python -c '
import json, sys
svc = sys.argv[1]
rows = [json.loads(l) for l in sys.stdin if l.strip()]
for r in rows:
    if r.get("Service") == svc:
        print(r.get("State", "?") + " " + r.get("Status", ""))
        break
else:
    print("absent")
' "${svc}" 2>/dev/null)"
  case "${state}" in
    running*) row ok "container ${svc}" "${state}" ;;
    *)        row FAIL "container ${svc}" "${state}" ;;
  esac
done < <(medialab_services; medialab_third_party_services)

# 2b. Staging folders: qBittorrent saves here, the pipeline moves into the
# library. Missing folders are created by qBittorrent on first use, but a
# warning beats a surprise; MEDIA_HOST_DIR comes from the root .env.
media_host_dir="$(grep -E '^MEDIA_HOST_DIR=' "${REPO_ROOT}/.env" 2>/dev/null | cut -d= -f2- | tr -d '"')"
if [ -n "${media_host_dir}" ]; then
  for sub in Movies Shows; do
    if [ -d "${media_host_dir}/_incoming/${sub}" ]; then
      row ok "staging ${sub}" "${media_host_dir}/_incoming/${sub}"
    else
      row WARN "staging ${sub}" "${media_host_dir}/_incoming/${sub} missing"
    fi
  done
fi

# 3. qBittorrent WebUI (published on gluetun) and host Jellyfin
code="$(http_code "${QB_URL}/api/v2/app/version")"
case " ${QB_UP_STATUSES} " in
  *" ${code} "*) row ok "qBittorrent web ui" "${QB_URL} -> ${code}" ;;
  *)             row FAIL "qBittorrent web ui" "${QB_URL} -> ${code}" ;;
esac

body="$(http_body "${JELLYFIN_URL}/health")"
if [ "${body}" = "Healthy" ]; then
  row ok "jellyfin" "${JELLYFIN_URL}/health -> ${body}"
else
  row FAIL "jellyfin" "${JELLYFIN_URL}/health -> ${body:-no response}"
fi

# 4. Gateway health, both downstream workers true, VPN bound
health="$(http_body "${GATEWAY_URL}/api/v1/health")"
gateway_ok="$(printf '%s' "${health}" | python -c '
import json, sys
try:
    d = json.load(sys.stdin)
except Exception:
    print("no"); sys.exit()
down = d.get("downstream", {})
print("yes" if d.get("status") == "online" and all(down.values()) and down else "no")
' 2>/dev/null)"
if [ "${gateway_ok}" = "yes" ]; then
  row ok "gateway health" "${health}"
else
  row FAIL "gateway health" "${health:-no response}"
fi

# The downloader refuses every download while this is false; the stack is up
# but useless for its purpose, so it is a failure, not a warning.
vpn_bound="$(printf '%s' "${health}" | python -c '
import json, sys
try:
    print("yes" if json.load(sys.stdin).get("vpn_interface_bound") else "no")
except Exception:
    print("no")
' 2>/dev/null)"
if [ "${vpn_bound}" = "yes" ]; then
  row ok "vpn bound" "qBittorrent bound to an accepted VPN interface"
else
  row FAIL "vpn bound" "downloader reports VPN not bound; downloads are refused"
fi

# Jobs parked by the health poll. A warning, not a failure: the stack is up, a
# job wants a human (see /jobs NEEDS_ATTENTION in Discord).
needs_attention="$(printf '%s' "${health}" | python -c '
import json, sys
try:
    print(int(json.load(sys.stdin).get("needs_attention", 0)))
except Exception:
    print(0)
' 2>/dev/null)"
if [ "${needs_attention:-0}" -gt 0 ]; then
  row WARN "jobs need attention" "${needs_attention} job(s); run /jobs NEEDS_ATTENTION in Discord"
else
  row ok "jobs need attention" "none"
fi

# Media-ready Discord messages. A broken Discord cannot report itself, so a
# refused or overdue message and a bot that stopped collecting show up here.
notice_state="$(printf '%s' "${health}" | python -c '
import json, sys
try:
    print(", ".join(json.load(sys.stdin)["notice_warnings"]) or "ok")
except Exception:
    print("unknown")
' 2>/dev/null)"
case "${notice_state:-unknown}" in
  ok) row ok "discord messages" "no problems" ;;
  unknown) row WARN "discord messages" "the gateway does not say" ;;
  *) row WARN "discord messages" "${notice_state}; see Discord messages in the web UI settings" ;;
esac

# Leftovers never make the stack unhealthy. The key is read inside python so it
# shows up neither in the output nor in the process list.
leftovers="$(python - "${GATEWAY_URL}/api/v1/library/leftovers" "${REPO_ROOT}/medialab-orchestrator/.env" \
  "${LEFTOVERS_TIMEOUT_SECONDS}" 2>/dev/null <<'PY'
import json, sys, urllib.request

url, env_file, timeout = sys.argv[1:]
with open(env_file, encoding="utf-8") as lines:
    key = next(line.split("=", 1)[1].strip().strip("\"'") for line in lines if line.startswith("API_KEY="))
request = urllib.request.Request(url, headers={"X-API-Key": key})
with urllib.request.urlopen(request, timeout=float(timeout)) as answer:
    print(len(json.load(answer)["leftovers"]))
PY
)"
case "${leftovers}" in
  0) row ok "leftovers" "none" ;;
  "") row WARN "leftovers" "could not be checked" ;;
  *) row ok "leftovers" "${leftovers} found; see Library, Clean up in the web UI" ;;
esac

# 5. Web UI answering
body="$(http_body "${WEB_URL}/health")"
if printf '%s' "${body}" | grep -q '"online"'; then
  row ok "web ui" "${WEB_URL}/health -> ${body}"
else
  row FAIL "web ui" "${WEB_URL}/health -> ${body:-no response}"
fi

# 6. Bot logged in since its container last started
cid="$(docker ps --filter "label=com.docker.compose.service=${BOT_SERVICE}" --format '{{.ID}}' 2>/dev/null | head -n1)"
if [ -z "${cid}" ]; then
  row FAIL "bot logged in" "no running ${BOT_SERVICE} container"
else
  started="$(docker inspect --format '{{.State.StartedAt}}' "${cid}" 2>/dev/null)"
  login_line="$(docker logs --since "${started}" "${cid}" 2>&1 | grep -E 'Logged in as' | tail -n1)"
  if [ -n "${login_line}" ]; then
    row ok "bot logged in" "${login_line#*INFO:medialab_bot.main:}"
  else
    row FAIL "bot logged in" "no 'Logged in as' since container start ${started}"
  fi
fi

# 7. Job database backup (bin/medialab-backup.sh): off is fine, on must be fresh.
BACKUP_STATUS_FILE="$(medialab_backup_status_file)"
BACKUP_MAX_AGE_SECONDS=$((48 * 60 * 60))
backup_task="$(powershell.exe -NoProfile -Command \
  "if (Get-ScheduledTask -TaskName '${MEDIALAB_BACKUP_TASK}' -ErrorAction SilentlyContinue) { 'yes' }" \
  2>/dev/null | tr -d '\r')"
if [ "${backup_task}" != "yes" ]; then
  row ok "job db backup" "disabled"
else
  last_success="$(sed -n 's/.*"last_success": *"\([^"]*\)".*/\1/p' "${BACKUP_STATUS_FILE}" 2>/dev/null)"
  last_error="$(sed -n 's/.*"last_error": *"\([^"]*\)".*/\1/p' "${BACKUP_STATUS_FILE}" 2>/dev/null)"
  success_epoch="$(date -d "${last_success:-1970-01-01}" +%s 2>/dev/null || echo 0)"
  if [ $(( $(date +%s) - success_epoch )) -lt "${BACKUP_MAX_AGE_SECONDS}" ]; then
    row ok "job db backup" "last copy ${last_success}"
  else
    row FAIL "job db backup" "no copy in 48h: ${last_error:-never ran} (bin/medialab-backup.sh status)"
  fi
fi

exit "${status}"
