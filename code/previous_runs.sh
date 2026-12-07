#!/usr/bin/env bash
# Make the results of earlier Feynman computations available to this run.
#
# Every computation named by the `previous` parameter and/or by code/PREVIOUS.md
# is downloaded straight into $OUT, the working directory Feynman runs in, so
# prior output and this run's new output form one merged tree instead of sitting
# in separate folders. Existing files are always overwritten, and the merge runs
# before code/run copies PROMPT.md and the agent config into $OUT, so those
# copies win any conflict.
#
# Nothing is injected into the agent instructions: Feynman picks up the prior
# work from the working directory itself. This is the read-only parallel to
# `resume`, which continues a previous session instead of reading its output.
#
# Usage:
#   previous_runs.sh [spec ...]
# A spec is a computation ID, optionally named ("name = <uuid>"); several may be
# given in one argument, separated by commas or newlines.
#
# Env: OUT, PREVIOUS_FILE, CODE_OCEAN_API_TOKEN, JOBS.
set -euo pipefail

CODE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT="${OUT:-/root/capsule/results}"
PREVIOUS_FILE="${PREVIOUS_FILE:-$CODE_DIR/PREVIOUS.md}"
DEST_ROOT="$OUT"

uuid_re='[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}'
placeholder=00000000-0000-0000-0000-000000000000

ids=()
names=()

add_spec() { # free text holding one computation ID, optionally named
  local raw="$1" id name i
  id="$(grep -Eom1 "$uuid_re" <<<"$raw" || true)"
  [[ -z "$id" || "$id" == "$placeholder" ]] && return 0
  for i in "${ids[@]+"${ids[@]}"}"; do
    [[ "$i" == "$id" ]] && return 0
  done
  # The name is whatever the line says around the ID: before it by preference.
  # It only labels the run in this script's output; nothing is nested under it.
  name="$(sed -E 's/^[[:space:]]*[-*>]*[[:space:]]*//; s/[[:space:]]*[:=,][[:space:]]*$//; s/^["`'"'"']+//; s/["`'"'"']+$//; s/[[:space:]]+$//' <<<"${raw%%"$id"*}")"
  if [[ -z "$name" ]]; then
    name="$(sed -E 's/^[[:space:]]*[:=,-]*[[:space:]]*//; s/[[:space:]]+$//' <<<"${raw#*"$id"}")"
  fi
  [[ -z "$name" ]] && name="$id"
  ids+=("$id")
  names+=("$name")
}

# Specs passed as arguments (the `previous` parameter): comma or newline separated.
if [[ $# -gt 0 ]]; then
  while IFS= read -r line; do
    add_spec "$line"
  done < <(printf '%s\n' "$@" | tr ',' '\n')
fi

# Specs listed in PREVIOUS.md: bullet lines starting at the left margin, so the
# examples indented inside that file stay examples.
if [[ -f "$PREVIOUS_FILE" ]]; then
  while IFS= read -r line; do
    add_spec "$line"
  done < <(grep -E '^-[[:space:]]+' "$PREVIOUS_FILE" || true)
fi

if [[ ${#ids[@]} -eq 0 ]]; then
  echo "no previous computations requested"
  exit 0
fi

source "$CODE_DIR/computation_download.sh"

# Prior results are reference material: no session internals.
export SKIP_HIDDEN=1

# One flat merge into the working directory, in the order the runs were named:
# where two runs produced the same path, the later one wins.
mkdir -p "$DEST_ROOT"
for i in "${!ids[@]}"; do
  echo "merging previous run ${names[i]} (computation ${ids[i]}) into $DEST_ROOT"
  download_computation "${ids[i]}" "$DEST_ROOT"
done

# The notes in PREVIOUS.md travel with the results they describe.
if [[ -f "$PREVIOUS_FILE" ]]; then
  cp -f "$PREVIOUS_FILE" "$DEST_ROOT/PREVIOUS.md"
fi
