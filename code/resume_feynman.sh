#!/usr/bin/env bash
# Resume a Feynman session captured in a previous computation's results.
#
# Downloads that computation's result files into $OUT if no session is there
# yet, discovers the session inside $OUT/.feynman/sessions, and launches Feynman on it.
#
# Usage:
#   ./resume_feynman.sh                   # COMPUTATION_ID from env/.env, newest session
#   ./resume_feynman.sh <COMPUTATION_ID>  # explicit computation
#   ./resume_feynman.sh --list            # list discovered sessions, launch nothing
#   FEYNMAN_SESSION=<uuid> ./resume_feynman.sh   # pin a specific session
#
# Env (may come from code/.env): COMPUTATION_ID, CODE_OCEAN_API_TOKEN, OUT,
# FEYNMAN_SESSION, JOBS, CODE_OCEAN_DOMAIN.
#
# Any extra arguments are passed through to feynman, so the caller controls
# --mode/--model/--thinking/--prompt; code/run passes --mode json here too, and
# pipes this script's stdout through stream_events.py.
set -euo pipefail

CODE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "$CODE_DIR/.env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source "$CODE_DIR/.env"
  set +a
fi

list_only=false
if [[ "${1:-}" == --list ]]; then
  list_only=true
  shift
fi

id="${COMPUTATION_ID:-}"
if [[ $# -gt 0 && "$1" != -* ]]; then
  id="$1"
  shift
fi
OUT="${OUT:-/root/capsule/results}"
# same Feynman home as code/run, so the agent config copied there is used
export FEYNMAN_HOME="${FEYNMAN_HOME:-$OUT}"
dir="$OUT"
sessions="$dir/.feynman/sessions"

# Nothing to resume: no computation set and no sessions already here. Skip the
# download entirely and just open Feynman.
if [[ -z "$id" && ! -d "$sessions" ]]; then
  if [[ "$list_only" == true ]]; then
    echo "no COMPUTATION_ID set and no sessions in $sessions"
    exit 0
  fi
  echo "no COMPUTATION_ID set; opening a fresh Feynman session in $dir"
  mkdir -p "$dir"
  cd "$dir"
  exec feynman --cwd "$dir" "$@"
fi

# --- computation download ---------------------------------------------------
# download_computation pulls every result file of a computation into $OUT,
# preserving layout. Shared with previous_runs.sh.
# shellcheck disable=SC1091
source "$CODE_DIR/computation_download.sh"

# Guard on the sessions folder, not on .feynman: the capsule run script seeds
# $OUT/.feynman/agent with the agent config before this script is reached.
if [[ -n "$id" && ! -d "$sessions" ]]; then
  echo "downloading computation $id into $dir"
  download_computation "$id"
fi

if [[ ! -d "$sessions" ]]; then
  echo "no sessions folder at $sessions; this computation holds no Feynman session" >&2
  exit 1
fi

# Newest first, so the default pick is the last session that ran.
mapfile -t entries < <(
  find "$sessions" -mindepth 1 -maxdepth 1 -printf '%T@\t%p\n' | sort -rn | cut -f2-
)
if [[ ${#entries[@]} -eq 0 ]]; then
  echo "$sessions is empty" >&2
  exit 1
fi

session_id() { local b; b=$(basename "$1"); echo "${b%.*}"; }

if [[ "$list_only" == true ]]; then
  echo "sessions in $sessions (newest first):"
  for e in "${entries[@]}"; do
    printf '  %s\t%s\n' "$(session_id "$e")" "$(date -r "$e" '+%Y-%m-%d %H:%M')"
  done
  exit 0
fi

# Feynman takes --session <path|id>; the session file path is the reliable form.
session="${FEYNMAN_SESSION:-}"
if [[ -n "$session" && ! -e "$session" ]]; then
  match=$(printf '%s\n' "${entries[@]}" | grep -m1 -F -- "$session" || true)
  if [[ -z "$match" ]]; then
    echo "no session matching '$session' in $sessions" >&2
    exit 1
  fi
  session="$match"
fi
if [[ -z "$session" ]]; then
  session="${entries[0]}"
  if [[ ${#entries[@]} -gt 1 ]]; then
    echo "${#entries[@]} sessions found; resuming the newest."
    echo "Pin another with FEYNMAN_SESSION=<id or path>, or list them with --list."
  fi
fi
echo "resuming $(session_id "$session")"

cd "$dir"
exec feynman --session-dir "$sessions" --session "$session" "$@"
