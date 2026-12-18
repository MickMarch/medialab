# Spec: Back up the orchestrator job database

Status: Draft
Issue: MickMarch/medialab#185

Allowed statuses: Draft, Approved, Shipped, Superseded. No implementation code
before Approved. No version numbers anywhere in a spec.

## Problem

The job table, watchlist and followed shows live in SQLite at
`/app/data/orchestrator.db` inside the `orchestrator-data` Docker volume. There
is no copy anywhere. A Docker reset, a pruned volume or a corrupt file loses
follow state and download history with no way back.

The owner wants daily copies in Google Drive, chosen during setup but optional,
switchable on and off at any time, and loud when Drive is missing or the copy
fails.

Observed on 2026-12-18: Docker Desktop cannot bind-mount the Google Drive for
desktop drive (`G:\My Drive`). A container wrote a file into the mount and read
it back, but Windows never saw it; a file written from Windows never appeared
in the container. The mount resolves to a private directory inside Docker's
VM. Mounting Drive into a container would look healthy and save nothing.

## Goal and non-goals

Goal: a consistent daily snapshot of `orchestrator.db`, kept locally and copied
to a folder the owner picks (Google Drive here), with a documented restore,
turned on or off by one command or the setup wizard, and every failure visible
in `medialab-doctor` and as one Discord notice per change of state.

Non-goals: backing up media files, qBittorrent state, Jellyfin's own database,
or `.env` secrets. Proving that Google uploaded a file: the job can see whether
the synced folder exists and accepts a write, not whether Google's sync client
later uploads it. Point-in-time recovery finer than one day.

## Design

Everything runs on the host. Nothing in the stack mounts the synced folder.

```
scheduled task (daily, and at logon if a run was missed)
  -> bin/medialab-backup.sh run
       1. snapshot: docker exec orchestrator python, sqlite3 backup API,
          into /app/data/backups/orchestrator-<UTC stamp>.db (same volume)
       2. docker cp the snapshot to <repo>/backups/ (local copy, gitignored)
       3. integrity check on the local copy (PRAGMA integrity_check)
       4. copy every local snapshot missing from the target folder into it
       5. prune: keep the newest BACKUP_KEEP (default 14) in each place
       6. write backups/status.json; notify Discord when the state changes
```

### Command

`bin/medialab-backup.sh`:

| Subcommand | Effect |
|---|---|
| `enable <folder>` | Saves the folder in `backups/config.env`, registers the scheduled task, runs once now. |
| `disable` | Unregisters the task. Keeps every snapshot and the config. |
| `run` | One backup now, steps 1 to 6. Exit 0 on full success, 1 when the local snapshot failed, 2 when only the copy to the target failed. |
| `status` | Prints enabled or not, target folder, last success, last error. |
| `restore <snapshot>` | Stops the orchestrator, keeps the current DB beside it as `orchestrator.db.before-restore`, copies the snapshot in, starts the orchestrator. Asks for confirmation. |

### Failure handling

| Failure | Detected by | Result |
|---|---|---|
| Orchestrator container down | `docker exec` fails | No snapshot. State `failed`, exit 1. |
| Snapshot corrupt | integrity check | Local copy deleted, state `failed`, exit 1. |
| Target folder missing (Drive not running, drive letter gone) | folder does not exist | Local snapshot kept. State `target-unreachable`, exit 2. Next successful run copies every snapshot the target is missing. |
| Target not writable or full | copy fails | Same as above. |
| Machine off at the scheduled time | task setting "run as soon as possible after a missed start" | Runs at next logon. |

`status.json` holds `state` (`ok`, `target-unreachable`, `failed`),
`last_success`, `last_error`, `target`. Doctor adds one row: `ok` when enabled
and the last success is under 48 hours old, `FAIL` with the error otherwise,
and `ok  backup  disabled` when off. A Discord notice through the existing
`DISCORD_NOTIFY_WEBHOOK_URL` is sent on a change of state only, never every
day, and never when the URL is unset.

### Setup wizard (medialab-setup)

A new optional host step, "Daily job database backup". Skipped by default. When
chosen it asks for the folder, suggesting Google Drive's `My Drive` when it
exists, refuses a path that Docker would need to mount (none is needed) or that
does not exist, and runs `medialab-backup.sh enable`. `update` leaves the
choice as it is. The owner's work OneDrive is never suggested.

## Decisions

1. Host scheduled task, not a loop inside the orchestrator. Rejected the
   in-container loop because the container cannot reach Google Drive (observed
   above) and would need a host copier anyway; one host job is simpler.
2. SQLite backup API through `docker exec`, not copying the file. A plain copy
   of a live SQLite file can be torn mid-write.
3. Always keep a local copy first. Rejected writing only to Drive: when Drive
   is offline there would be no backup at all.
4. Notify on change of state, not on every failure. A Drive that stays offline
   for a week sends one notice, then one when it recovers.
5. Fourteen snapshots kept, configurable with `BACKUP_KEEP`. The DB is a few
   MB, so space is not a concern.

## Open questions

1. Scheduled time: 04:00 local is assumed (the PC is usually on, nothing
   heavy running). Confirm or pick another.

## Test plan

Root repo (`bin/tests`, plain bash tests like `test_lib.sh`):

- `run` with a fake `docker` writes a snapshot locally and to the target and
  prunes to `BACKUP_KEEP`.
- Missing target: local snapshot kept, exit 2, `status.json` state
  `target-unreachable`; the next run with the target back copies the backlog.
- Failed `docker exec`: exit 1, state `failed`, nothing pruned.
- Corrupt snapshot (integrity check fails): local copy removed, exit 1.
- Notice sent only when the state changes; none when the webhook URL is unset.
- Doctor row for enabled-ok, enabled-stale, and disabled.

medialab-setup:

- The backup step is skipped unless chosen; choosing it calls `enable` with
  the folder; a missing folder is refused; `update` does not prompt again.

Manual, once: `enable` into `G:\My Drive\medialab-backups`, confirm the file
appears in Drive on the web, run `restore` into a throwaway copy.

## Rollout

1. Root PR: `bin/medialab-backup.sh`, doctor row, `.gitignore` for `backups/`,
   `docs/host-setup.md` section, README pointer.
2. medialab-setup PR: optional host step; release and bump the pin.
3. Owner runs `bin/medialab-backup.sh enable "G:\My Drive\medialab-backups"`
   (or the wizard step). No migration; no service image changes.
