#!/usr/bin/env bash
# Writes games.tsv and games.sha256 from the games catalogue, games.json, named by $1.
set -euo pipefail

games=${1:?usage: ./build.sh path/to/games.json}
here=$(cd "$(dirname "$0")" && pwd)
table=$here/games.tsv
new=$(mktemp)
trap 'rm -f "$new"' EXIT

jq -r -L "$here" -f "$here/table.jq" "$games" > "$new"

rows=$(($(wc -l < "$new") - 1))
before=0
if [ -f "$table" ]; then before=$(($(wc -l < "$table") - 1)); fi

# An empty table, or one a tenth shorter, means the catalogue was read wrong.
if [ "$rows" -lt 1 ] || { [ "${ALLOW_SHRINK:-}" != true ] && [ $((rows * 10)) -lt $((before * 9)) ]; }; then
  echo "error: the table would go from $before to $rows rows; ALLOW_SHRINK=true accepts that" >&2
  exit 1
fi

cat "$new" > "$table"
{
  openssl dgst -sha256 -r "$table" | cut -d ' ' -f 1
  printf 'signed\t%s\n' "${SOURCE_DATE_EPOCH:-$(date +%s)}"
} > "$here/games.sha256"
echo "$rows rows"
