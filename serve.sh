#!/usr/bin/env bash
set -euo pipefail

port=${1:-8000}
if [[ $# -gt 1 || ! $port =~ ^[1-9][0-9]{0,4}$ ]] || (( port > 65535 )); then
  printf 'Usage: %s [port from 1 to 65535]\n' "$0" >&2
  exit 2
fi

cd "$(dirname "${BASH_SOURCE[0]}")"

preview_dir=".lake/build/preview/$port"
source_dir="verso/$preview_dir/source"
site_dir="verso/$preview_dir/site"

# Zola builds a copy of the site in which Verso has checked and rendered the lean4 code blocks.
rm -rf "$source_dir"
(cd verso && lake exe snippets .. "$preview_dir/source")
zola --root "$source_dir" build --base-url "http://127.0.0.1:$port" --output-dir "$site_dir" --force

exec python3 -u -m http.server "$port" --bind 127.0.0.1 --directory "$site_dir"
