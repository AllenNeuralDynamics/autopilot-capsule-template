#!/usr/bin/env bash
# Download the result files of a Code Ocean computation.
#
# Sourced as a library by resume_feynman.sh (resume a session) and by
# previous_runs.sh (make earlier runs available as sources):
#
#   source computation_download.sh
#   download_computation <COMPUTATION_ID> [DEST_DIR]
#
# Env: CODE_OCEAN_API_TOKEN (required), CODE_OCEAN_DOMAIN, JOBS,
#      SKIP_HIDDEN=1  skip dot-files and dot-folders such as .feynman.
# Requires curl, jq.

API="${CODE_OCEAN_DOMAIN:-https://codeocean.allenneuraldynamics.org}/api/v1/computations"
JOBS="${JOBS:-16}"

co_walk() { # id path -> prints file paths
  local body; body=$(jq -nc --arg p "$2" 'if $p=="" then {} else {path:$p} end')
  curl -fsS -u "$CODE_OCEAN_API_TOKEN:" -H 'Content-Type: application/json' -d "$body" "$API/$1/results" |
    jq -r '.items[] | "\(.type)\t\(.path)"' |
    while IFS=$'\t' read -r t p; do
      if [ "$t" = folder ]; then co_walk "$1" "$p"; else echo "$p"; fi
    done
}

co_fetch() { # id path dest
  local u dst="$3/$2"; mkdir -p "$(dirname "$dst")"
  u=$(curl -fsS -u "$CODE_OCEAN_API_TOKEN:" -G --data-urlencode "path=$2" "$API/$1/results/urls" | jq -r .download_url)
  curl -fsS -o "$dst" "$u"
}

download_computation() { # id [dest]
  local cid dest list
  cid=$(printf '%s' "$1" | tr -d '[:space:]')
  dest="${2:-${OUT:-/root/capsule/results}}"
  : "${cid:?no computation id to download}"
  : "${CODE_OCEAN_API_TOKEN:?set your API token before running}"
  command -v curl >/dev/null || { echo "curl is required to download a computation" >&2; exit 1; }
  command -v jq >/dev/null || { echo "jq is required to download a computation" >&2; exit 1; }
  mkdir -p "$dest"
  list="$(mktemp)"
  if [ "${SKIP_HIDDEN:-0}" = 1 ]; then
    co_walk "$cid" "" | grep -Ev '(^|/)\.' > "$list" || true
  else
    co_walk "$cid" "" > "$list"
  fi
  export -f co_fetch; export API CODE_OCEAN_API_TOKEN
  xargs -a "$list" -d '\n' -P "$JOBS" -I{} bash -c 'co_fetch "$0" "$1" "$2"' "$cid" {} "$dest"
  echo "$cid: $(wc -l < "$list") files -> $dest"
  rm -f "$list"
}
