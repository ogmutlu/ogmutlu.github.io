#!/usr/bin/env bash
set -euo pipefail

port=${1:-8000}
if [[ $# -gt 1 || ! $port =~ ^[1-9][0-9]{0,4}$ ]] || (( port > 65535 )); then
  printf 'Usage: %s [port from 1 to 65535]\n' "$0" >&2
  exit 2
fi

cd "$(dirname "${BASH_SOURCE[0]}")"

preview="verso/.lake/build/preview/$port"
mkdir -p "$preview"
zola=

# Verso checks and renders the lean4 code blocks in a fresh copy of the site. Only the files that
# changed then reach the copy that Zola watches, so Zola rebuilds and refreshes the browser.
render() {
  touch "$preview/started"
  rm -rf "$preview/next"
  (cd verso && lake exe snippets .. "../$preview/next") &&
    rsync --recursive --checksum --delete "$preview/next/" "$preview/source/"
}

# Deleting or renaming a file changes its folder, so -newer notices that too.
wait_for_change() {
  until [[ -n $(find zola.toml content static templates verso -path verso/.lake -prune \
      -o -newer "$preview/started" -print -quit 2>/dev/null) ]]; do
    if [[ -n $zola ]] && ! kill -0 "$zola" 2>/dev/null; then
      exit 1
    fi
    sleep 0.3
  done
}

until render; do
  echo 'The preview starts once this is fixed. Waiting for changes…' >&2
  wait_for_change
done

trap 'kill "$zola" 2>/dev/null || true' EXIT
zola --root "$preview/source" serve --port "$port" --output-dir "$preview/site" --force --debounce 100 &
zola=$!

while wait_for_change; do
  render || echo 'Still showing the last working version. Waiting for changes…' >&2
done
