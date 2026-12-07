#!/usr/bin/env bash
# Interactive mode: continue a previous Feynman run in a terminal session.
#
# This is the terminal-only counterpart to the reproducible run's `resume`
# parameter, and the two are deliberately separate:
#
#   resume (code/run --resume <id>)   headless, one shot, streams through
#                                     stream_events.py, exits when done.
#   interactive (this script)         launched from an interactive terminal,
#                                     hands the session to you at the Feynman
#                                     prompt and never runs under code/run.
#
# Both reuse the same download and session discovery in resume_feynman.sh and
# computation_download.sh, so nothing is duplicated; only the trigger, the
# gating and the output mode differ.
#
# Off by default, and keyed to INTERACTIVE_COMPUTATION_ID alone: COMPUTATION_ID
# belongs to the reproducible resume path and is never read here. With
# INTERACTIVE_COMPUTATION_ID unset, this exits silently and the terminal is a
# normal bare shell.
#
# Usage:
#   ./interactive_mode.sh                 # continue INTERACTIVE_COMPUTATION_ID
#   ./interactive_mode.sh <COMPUTATION_ID># continue that computation
#   ./interactive_mode.sh --list          # list sessions, launch nothing
#
# Env (may come from code/.env):
#   INTERACTIVE_COMPUTATION_ID  computation ID to continue; unset/0/off = bare shell
#   INTERACTIVE_SESSION         pin one session instead of the newest
#   INTERACTIVE_PREVIOUS        earlier computations to merge in as read-only
#                               sources (same specs as the `previous` parameter)
#   CODE_OCEAN_API_TOKEN, OUT, JOBS
set -euo pipefail

CODE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "$CODE_DIR/.env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source "$CODE_DIR/.env"
  set +a
fi

OUT="${OUT:-/root/capsule/results}"
AGENT_CONFIG_DIR="$OUT/.feynman/agent"

list_only=false
if [[ "${1:-}" == --list ]]; then
  list_only=true
  shift
fi

# --- what to continue -------------------------------------------------------
# An explicit argument wins, otherwise INTERACTIVE_COMPUTATION_ID. The all-zero
# placeholder and the plain off switches count as unset, so a commented-out
# .env line or a placeholder value never starts a session.
uuid_re='[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}'
id="${INTERACTIVE_COMPUTATION_ID:-}"
if [[ $# -gt 0 && "$1" != -* ]]; then
  id="$1"
  shift
fi
id="$(printf '%s' "$id" | tr -d '[:space:]')"
case "${id,,}" in
  0 | off | no | false | 00000000-0000-0000-0000-000000000000) id="" ;;
esac

if [[ -z "$id" ]]; then
  if [[ "$list_only" == true ]]; then
    echo "interactive mode is off: set INTERACTIVE_COMPUTATION_ID=<computation id>"
  fi
  exit 0
fi
if ! [[ "$id" =~ ^$uuid_re$ ]]; then
  echo "interactive mode: '$id' is not a computation ID" >&2
  exit 2
fi

if [[ "$list_only" == true ]]; then
  COMPUTATION_ID="$id" OUT="$OUT" bash "$CODE_DIR/resume_feynman.sh" --list
  exit 0
fi

echo "interactive mode: continuing computation $id in $OUT"

# --- earlier runs as read-only sources --------------------------------------
# The same merge the `previous` parameter does, for the rare case where a
# terminal session wants prior output alongside the session it continues.
previous="$(printf '%s' "${INTERACTIVE_PREVIOUS:-}" | sed -E 's/^[[:space:],]+|[[:space:],]+$//g')"
if [[ -n "$previous" && "$previous" != 00000000-0000-0000-0000-000000000000 ]]; then
  OUT="$OUT" bash "$CODE_DIR/previous_runs.sh" "$previous"
fi

# --- agent config -----------------------------------------------------------
# Same seeding as code/run, so a terminal session gets the capsule's own skills
# and instructions. resume_feynman.sh guards on the sessions folder rather than
# on .feynman, so writing the config here does not suppress the download.
mkdir -p "$AGENT_CONFIG_DIR"
cp -Rf "$CODE_DIR/.agents/." "$AGENT_CONFIG_DIR/"
cp -f "$CODE_DIR/AGENTS.md" "$AGENT_CONFIG_DIR/AGENTS.md"

# No --mode json here: the event stream exists for the headless run, while an
# interactive terminal wants Feynman's own TUI. COMPUTATION_ID is set only for
# the duration of this call, as the interface resume_feynman.sh expects.
COMPUTATION_ID="$id" OUT="$OUT" \
  FEYNMAN_SESSION="${INTERACTIVE_SESSION:-}" \
  exec bash "$CODE_DIR/resume_feynman.sh" "$@"
