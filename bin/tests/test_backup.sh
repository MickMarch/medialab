#!/usr/bin/env bash
# Tests for bin/medialab-backup.sh `run`, with stand-ins for docker and curl
# (bin/tests/fixtures/fakebin), so no stack or network is needed.
#
#   bin/tests/test_backup.sh
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="${HERE}/../medialab-backup.sh"
export PATH="${HERE}/fixtures/fakebin:${PATH}"
export BACKUP_NOTIFY_URL="http://notify.invalid/hook"
EXIT_TARGET_FAILED=2
EXIT_NO_SNAPSHOT=1

failures=0
check() {
  local label="$1" expected="$2" actual="$3"
  if [[ "${expected}" == "${actual}" ]]; then
    echo "PASS  ${label}"
  else
    echo "FAIL  ${label}"
    echo "      expected: ${expected}"
    echo "      actual:   ${actual}"
    failures=$((failures + 1))
  fi
}

fresh() { # sets WORK, LOCAL, TARGET; target folder exists unless $1 = missing
  WORK="$(mktemp -d)"
  LOCAL="${WORK}/local"; TARGET="${WORK}/target"
  mkdir -p "${LOCAL}"
  [ "${1:-}" = "missing" ] || mkdir -p "${TARGET}"
  printf 'BACKUP_TARGET=%q\nBACKUP_KEEP=%s\n' "${TARGET}" "${KEEP:-14}" > "${LOCAL}/config.env"
  export MEDIALAB_BACKUP_DIR="${LOCAL}" FAKE_CURL_LOG="${WORK}/curl.log"
  : > "${FAKE_CURL_LOG}"
}
count() { find "$1" -maxdepth 1 -name 'orchestrator-*.db' 2>/dev/null | wc -l | tr -d ' '; }
state() { sed -n 's/.*"state": *"\([^"]*\)".*/\1/p' "${LOCAL}/status.json"; }
notices() { wc -l < "${FAKE_CURL_LOG}" | tr -d ' '; }
run_backup() { "${SCRIPT}" run >/dev/null 2>&1; echo $?; }

fresh
check "a healthy run exits 0" "0" "$(run_backup)"
check "a healthy run keeps a local snapshot" "1" "$(count "${LOCAL}")"
check "a healthy run copies to the target" "1" "$(count "${TARGET}")"
check "a healthy run records ok" "ok" "$(state)"
check "a first healthy run sends no notice" "0" "$(notices)"

KEEP=2 fresh
for stamp in 20000101T000000Z 20000102T000000Z 20000103T000000Z; do
  printf 'old' > "${LOCAL}/orchestrator-${stamp}.db"
done
run_backup >/dev/null
check "pruning keeps the newest BACKUP_KEEP locally" "2" "$(count "${LOCAL}")"
check "pruning keeps the newest BACKUP_KEEP in the target" "2" "$(count "${TARGET}")"
check "pruning drops the oldest snapshots first" "orchestrator-20000103T000000Z.db" \
  "$(find "${LOCAL}" -name 'orchestrator-2000*' -printf '%f')"

fresh missing
check "an unreachable target exits 2" "${EXIT_TARGET_FAILED}" "$(run_backup)"
check "an unreachable target keeps the local snapshot" "1" "$(count "${LOCAL}")"
check "an unreachable target is recorded" "target-unreachable" "$(state)"
check "the failure sends one notice" "1" "$(notices)"
sleep 1
run_backup >/dev/null
check "a repeated failure sends no further notice" "1" "$(notices)"
mkdir -p "${TARGET}"
sleep 1
check "the target coming back exits 0" "0" "$(run_backup)"
check "the backlog reaches the target" "3" "$(count "${TARGET}")"
check "recovery sends a notice" "2" "$(notices)"

fresh
check "no orchestrator exits 1" "${EXIT_NO_SNAPSHOT}" "$(FAKE_DOCKER_MODE=down run_backup)"
check "no orchestrator is recorded as failed" "failed" "$(state)"

fresh
check "a corrupt snapshot exits 1" "${EXIT_NO_SNAPSHOT}" "$(FAKE_DOCKER_MODE=corrupt run_backup)"
check "a corrupt snapshot is not kept" "0" "$(count "${LOCAL}")"
check "a corrupt snapshot is not copied" "0" "$(count "${TARGET}")"

fresh missing
run_backup >/dev/null
check "the webhook URL never appears in curl's arguments" "0" \
  "$(grep '^args:' "${FAKE_CURL_LOG}.raw" | grep -c 'notify.invalid')"
check "the webhook URL reaches curl on stdin" "1" "$(grep -c 'url = "http://notify.invalid/hook"' "${FAKE_CURL_LOG}.raw")"

fresh
printf 'snap' > "${WORK}/snap.db"
export FAKE_DOCKER_LOG="${WORK}/docker.log"
echo y | "${SCRIPT}" restore "${WORK}/snap.db" >/dev/null 2>&1
check "restore writes through SQLite inside the container" "1" "$(grep -c '^exec fakecid python' "${FAKE_DOCKER_LOG}")"
check "restore never overwrites the live file with docker cp" "0" "$(grep -c 'cp .*fakecid:.*orchestrator.db' "${FAKE_DOCKER_LOG}")"
check "restore restarts the orchestrator" "1" "$(grep -c '^restart fakecid' "${FAKE_DOCKER_LOG}")"
: > "${FAKE_DOCKER_LOG}"
echo n | "${SCRIPT}" restore "${WORK}/snap.db" >/dev/null 2>&1
check "a declined restore changes nothing" "0" "$(grep -c 'python\|restart' "${FAKE_DOCKER_LOG}")"
unset FAKE_DOCKER_LOG

if [[ "${failures}" -eq 0 ]]; then
  echo "medialab-backup.sh: all checks passed"
else
  echo "medialab-backup.sh: ${failures} check(s) failed"
  exit 1
fi
