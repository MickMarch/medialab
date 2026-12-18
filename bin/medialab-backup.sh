#!/usr/bin/env bash
# Daily backup of the orchestrator job database (docs/specs/job-db-backup.md).
#
#   bin/medialab-backup.sh enable <folder>   save the target, register the daily task, run once
#   bin/medialab-backup.sh disable           unregister the task; snapshots and config stay
#   bin/medialab-backup.sh run               one backup now
#   bin/medialab-backup.sh status            enabled, target, last success, last error
#   bin/medialab-backup.sh restore <file>    put a snapshot back (asks first)
#
# Snapshots are taken with SQLite's backup API inside the orchestrator
# container, checked, copied to <repo>/backups/, then to the target folder.
# The target is never mounted into a container: Docker Desktop cannot see
# Google Drive's virtual drive. `run` exits 0 on success, 1 when no snapshot
# was made, 2 when only the copy to the target failed.
#
# Overrides for tests: MEDIALAB_BACKUP_DIR (local folder), BACKUP_NOTIFY_URL,
# MEDIALAB_BACKUP_SERVICE (compose service label of the container to back up).
set -uo pipefail
# Container paths such as /tmp must reach docker unchanged under Git Bash.
export MSYS_NO_PATHCONV=1

# shellcheck source=lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

BACKUP_DIR="$(medialab_backup_dir)"
CONFIG_FILE="${BACKUP_DIR}/config.env"
STATUS_FILE="$(medialab_backup_status_file)"
LOG_FILE="${BACKUP_DIR}/last-run.log"
ORCHESTRATOR_SERVICE="${MEDIALAB_BACKUP_SERVICE:-medialab-orchestrator}"
TASK_NAME="${MEDIALAB_BACKUP_TASK}"
TASK_TIME="04:00"
SNAPSHOT_PREFIX="orchestrator-"
SNAPSHOT_SUFFIX=".db"
# Only names this script writes are pruned: orchestrator-20261218T040000Z.db
SNAPSHOT_GLOB="${SNAPSHOT_PREFIX}[0-9]*T[0-9]*Z${SNAPSHOT_SUFFIX}"
PARTIAL_SUFFIX=".partial"
CONTAINER_TMP="/tmp/medialab-backup.db"
DEFAULT_KEEP=14
EXIT_OK=0
EXIT_NO_SNAPSHOT=1
EXIT_TARGET_FAILED=2
STATE_OK="ok"
STATE_TARGET="target-unreachable"
STATE_FAILED="failed"
BASH_EXE='C:\Program Files\Git\bin\bash.exe'

mkdir -p "${BACKUP_DIR}"

die() { echo "medialab-backup: $*" >&2; exit 1; }

# Windows paths (G:\My Drive\x) become Git Bash paths where cygpath exists.
to_posix() {
  if command -v cygpath >/dev/null 2>&1; then cygpath -u "$1"; else printf '%s' "$1"; fi
}

to_host() {
  if command -v cygpath >/dev/null 2>&1; then cygpath -w "$1"; else printf '%s' "$1"; fi
}

load_config() {
  BACKUP_TARGET=""
  BACKUP_KEEP="${DEFAULT_KEEP}"
  # shellcheck disable=SC1090
  [ -f "${CONFIG_FILE}" ] && . "${CONFIG_FILE}"
}

# Stored text loses quotes and line breaks so the plain sed reader can parse it.
json_escape() { printf '%s' "$1" | tr '"\r\n' "'  " | sed 's/\\/\\\\/g'; }

json_field() { # file key
  [ -f "$1" ] || return 0
  sed -n "s/.*\"$2\": *\"\([^\"]*\)\".*/\1/p" "$1" | head -n1
}

orchestrator_cid() {
  docker ps --filter "label=com.docker.compose.service=${ORCHESTRATOR_SERVICE}" \
    --format '{{.ID}}' 2>/dev/null | head -n1
}

notify() { # message; silent when no webhook is configured
  local url="${BACKUP_NOTIFY_URL:-}" cid
  if [ -z "${url}" ]; then
    cid="$(orchestrator_cid)"
    [ -n "${cid}" ] && url="$(docker exec "${cid}" printenv DISCORD_NOTIFY_WEBHOOK_URL 2>/dev/null)"
  fi
  [ -z "${url}" ] && return 0
  # The URL goes in on stdin, so it never shows in the process list.
  printf 'url = "%s"\n' "${url}" \
    | curl -s -m 10 -o /dev/null -K - -H 'Content-Type: application/json' \
      -d "{\"content\": \"$(json_escape "$1")\"}" || true
}

write_status() { # state error
  local state="$1" error="$2" previous last_success now
  previous="$(json_field "${STATUS_FILE}" state)"
  last_success="$(json_field "${STATUS_FILE}" last_success)"
  now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  [ "${state}" = "${STATE_OK}" ] && last_success="${now}"
  printf '{"state": "%s", "last_run": "%s", "last_success": "%s", "last_error": "%s", "target": "%s"}\n' \
    "${state}" "${now}" "${last_success}" "$(json_escape "${error}")" \
    "$(json_escape "${BACKUP_TARGET}")" > "${STATUS_FILE}"
  if [ "${state}" != "${previous}" ]; then
    if [ "${state}" = "${STATE_OK}" ]; then
      [ -n "${previous}" ] && notify "medialab backup recovered: copies are reaching ${BACKUP_TARGET} again."
    else
      notify "medialab backup ${state}: ${error}"
    fi
  fi
}

prune() { # folder keep
  local folder="$1" keep="$2"
  # Snapshot names sort by time; drop all but the newest ${keep}.
  rm -f "${folder}/"*"${PARTIAL_SUFFIX}" 2>/dev/null
  find "${folder}" -maxdepth 1 -name "${SNAPSHOT_GLOB}" -printf '%f\n' 2>/dev/null \
    | sort -r | tail -n "+$((keep + 1))" \
    | while read -r name; do rm -f "${folder}/${name}"; done
}

snapshot() { # prints the local snapshot path on success
  local cid name local_path check
  cid="$(orchestrator_cid)"
  [ -n "${cid}" ] || { echo "orchestrator container is not running"; return 1; }
  name="${SNAPSHOT_PREFIX}$(date -u +%Y%m%dT%H%M%SZ)${SNAPSHOT_SUFFIX}"
  local_path="${BACKUP_DIR}/${name}"
  # Backup API copy (consistent under concurrent writes), then integrity check.
  # The temp file can be root-owned (docker cp); clear it as root first.
  docker exec -u 0 "${cid}" rm -f "${CONTAINER_TMP}" >/dev/null 2>&1
  # Read-only open: a wrong DB_PATH fails instead of backing up a new empty file.
  check="$(docker exec "${cid}" python -c "
import os, sqlite3, sys
path = os.environ.get('DB_PATH', './data/orchestrator.db')
src = sqlite3.connect(f'file:{path}?mode=ro', uri=True)
dst = sqlite3.connect(sys.argv[1])
src.backup(dst)
src.close()
tables = dst.execute(\"SELECT count(*) FROM sqlite_master WHERE type = 'table'\").fetchone()[0]
print(dst.execute('PRAGMA integrity_check').fetchone()[0] if tables else 'no tables')
dst.close()
" "${CONTAINER_TMP}" 2>&1)"
  if [ "${check}" != "ok" ]; then
    docker exec -u 0 "${cid}" rm -f "${CONTAINER_TMP}" >/dev/null 2>&1
    echo "snapshot failed: ${check}"
    return 1
  fi
  if ! docker cp "${cid}:${CONTAINER_TMP}" "$(to_host "${local_path}")" >/dev/null 2>&1; then
    docker exec -u 0 "${cid}" rm -f "${CONTAINER_TMP}" >/dev/null 2>&1
    rm -f "${local_path}"
    echo "copying the snapshot out of the container failed"
    return 1
  fi
  docker exec -u 0 "${cid}" rm -f "${CONTAINER_TMP}" >/dev/null 2>&1
  printf '%s' "${local_path}"
}

copy_to_target() { # copies every local snapshot the target lacks
  local target name
  target="$(to_posix "${BACKUP_TARGET}")"
  [ -d "${target}" ] || { echo "target folder ${BACKUP_TARGET} is not reachable"; return 1; }
  for path in "${BACKUP_DIR}/"${SNAPSHOT_GLOB}; do
    [ -f "${path}" ] || continue
    name="$(basename "${path}")"
    [ -f "${target}/${name}" ] && continue
    if ! { cp "${path}" "${target}/${name}${PARTIAL_SUFFIX}" 2>/dev/null \
      && mv "${target}/${name}${PARTIAL_SUFFIX}" "${target}/${name}"; }; then
      rm -f "${target}/${name}${PARTIAL_SUFFIX}"
      echo "writing to ${BACKUP_TARGET} failed"
      return 1
    fi
  done
  prune "${target}" "${BACKUP_KEEP}"
}

cmd_run() {
  load_config
  local out
  if ! out="$(snapshot)"; then
    write_status "${STATE_FAILED}" "${out}"
    echo "${out}" >&2
    return "${EXIT_NO_SNAPSHOT}"
  fi
  prune "${BACKUP_DIR}" "${BACKUP_KEEP}"
  echo "snapshot ${out}"
  if [ -z "${BACKUP_TARGET}" ]; then
    write_status "${STATE_TARGET}" "no target folder configured"
    return "${EXIT_TARGET_FAILED}"
  fi
  if ! out="$(copy_to_target)"; then
    write_status "${STATE_TARGET}" "${out}; local snapshot kept"
    echo "${out}" >&2
    return "${EXIT_TARGET_FAILED}"
  fi
  write_status "${STATE_OK}" ""
  echo "copied to ${BACKUP_TARGET}"
  return "${EXIT_OK}"
}

task_registered() {
  powershell.exe -NoProfile -Command \
    "if (Get-ScheduledTask -TaskName '${TASK_NAME}' -ErrorAction SilentlyContinue) { 'yes' }" 2>/dev/null \
    | tr -d '\r' | grep -q yes
}

cmd_enable() {
  local folder="${1:-}"
  [ -n "${folder}" ] || die "usage: enable <folder>"
  [ -d "$(to_posix "${folder}")" ] || die "folder ${folder} does not exist; create it first"
  # The repo path is embedded in a bash command inside a PowerShell string.
  case "${REPO_ROOT}${LOG_FILE}" in
    *"'"* | *'$'* | *'`'* | *'"'*) die "repo path ${REPO_ROOT} has a quote, \$ or backtick; move the checkout" ;;
  esac
  printf 'BACKUP_TARGET=%q\nBACKUP_KEEP=%s\n' "${folder}" "${DEFAULT_KEEP}" > "${CONFIG_FILE}"
  local run_cmd="cd '${REPO_ROOT}' && bin/medialab-backup.sh run > '${LOG_FILE}' 2>bin/medialab-backup.sh run > backups/last-run.log 2>&1"1"
  powershell.exe -NoProfile -Command "
\$ErrorActionPreference = 'Stop'
\$action = New-ScheduledTaskAction -Execute '${BASH_EXE}' -Argument \"-lc \`\"${run_cmd}\`\"\"
\$trigger = New-ScheduledTaskTrigger -Daily -At '${TASK_TIME}'
\$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable
Register-ScheduledTask -TaskName '${TASK_NAME}' -Action \$action -Trigger \$trigger -Settings \$settings -RunLevel Limited -Force | Out-Null
" || die "registering the scheduled task failed"
  task_registered || die "the scheduled task is not visible after registering it"
  echo "enabled: daily at ${TASK_TIME} to ${folder}"
  cmd_run
}

cmd_disable() {
  if task_registered; then
    powershell.exe -NoProfile -Command \
      "Unregister-ScheduledTask -TaskName '${TASK_NAME}' -Confirm:\$false -ErrorAction Stop" >/dev/null 2>&1
    task_registered && die "the scheduled task is still registered"
  fi
  echo "disabled; snapshots in ${BACKUP_DIR} and the target folder are kept"
}

cmd_status() {
  load_config
  if task_registered; then echo "enabled  daily at ${TASK_TIME}"; else echo "disabled"; fi
  echo "target   ${BACKUP_TARGET:-none}"
  echo "state    $(json_field "${STATUS_FILE}" state)"
  echo "success  $(json_field "${STATUS_FILE}" last_success)"
  echo "error    $(json_field "${STATUS_FILE}" last_error)"
}

cmd_restore() {
  local file="${1:-}" cid answer out
  [ -f "${file}" ] || die "usage: restore <snapshot file>"
  cid="$(orchestrator_cid)"
  [ -n "${cid}" ] || die "orchestrator container is not running"
  read -r -p "Replace the live job database with ${file}? The current one is kept beside it as .before-restore. [y/N] " answer
  [ "${answer}" = "y" ] || die "cancelled"
  docker cp "$(to_host "${file}")" "${cid}:${CONTAINER_TMP}" >/dev/null || die "copying the snapshot in failed"
  # Runs as the container's own user through SQLite's backup API: the live file
  # keeps its owner, writers are locked out for the copy, and a stale journal
  # cannot roll back into the result.
  out="$(docker exec "${cid}" python -c "
import os, sqlite3, sys
path = os.environ.get('DB_PATH', './data/orchestrator.db')
live = sqlite3.connect(f'file:{path}?mode=rw', uri=True)
keep = sqlite3.connect(path + '.before-restore')
live.backup(keep)
keep.close()
snap = sqlite3.connect(f'file:{sys.argv[1]}?mode=ro', uri=True)
if snap.execute('PRAGMA integrity_check').fetchone()[0] != 'ok':
    sys.exit('snapshot failed its integrity check')
snap.backup(live)
print('ok')
" "${CONTAINER_TMP}" 2>&1)"
  docker exec -u 0 "${cid}" rm -f "${CONTAINER_TMP}" >/dev/null 2>&1
  [ "${out}" = "ok" ] || die "restore failed: ${out}"
  docker restart "${cid}" >/dev/null || die "restarting the orchestrator failed"
  echo "restored ${file}; the previous database is kept beside it as orchestrator.db.before-restore"
}

case "${1:-}" in
  enable) shift; cmd_enable "$@" ;;
  disable) cmd_disable ;;
  run) cmd_run ;;
  status) cmd_status ;;
  restore) shift; cmd_restore "$@" ;;
  *) die "usage: $(basename "$0") enable <folder> | disable | run | status | restore <file>" ;;
esac
