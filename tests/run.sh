#!/usr/bin/env bash
# Tests of the committed 3DS games table and build.sh using offline fixtures.
# usage: tests/run.sh      (exit 0 when every test passes)
set -u

root=$(cd "$(dirname "$0")/.." && pwd)
fixture=$root/tests/table.tsv
catalogue=$root/tests/catalogue.json
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

passed=0
failed=0
ok() { passed=$((passed + 1)); echo "ok - $1"; }
bad() { failed=$((failed + 1)); echo "not ok - $1"; [ -z "${2:-}" ] || echo "    $2"; }

# --- committed table & hash ----------------------------------------------------------------------------------------

expected_header=$(printf 'title\tkind\tupdate\tdlc\treleased\tgenres\tfeatures\tlanguages\tplatform\tname\tpublisher\tproduct')
if [ "$(head -n 1 "$root/games.tsv")" = "$expected_header" ]; then
  ok "games.tsv has the expected header"
else
  bad "games.tsv has the expected header"
fi

bad_cols=$(awk -F '\t' 'NF != 12 { print NR; exit }' "$root/games.tsv")
if [ -z "$bad_cols" ]; then
  ok "every row of games.tsv has 12 columns"
else
  bad "every row of games.tsv has 12 columns" "line $bad_cols"
fi

if tail -n +2 "$root/games.tsv" | LC_ALL=C sort -t $'\t' -k1,1 -c 2> /dev/null; then
  ok "games.tsv is sorted by title ID"
else
  bad "games.tsv is sorted by title ID"
fi

dups=$(tail -n +2 "$root/games.tsv" | cut -f 1 | sed 's/^........//' | sort | uniq -d | head -n 3)
if [ -z "$dups" ]; then
  ok "no two rows share the last eight title ID digits"
else
  bad "no two rows share the last eight title ID digits" "$dups"
fi

if [ "$(openssl dgst -sha256 -r "$root/games.tsv" | cut -d ' ' -f 1)" = "$(head -n 1 "$root/games.sha256")" ]; then
  ok "games.sha256 matches games.tsv"
else
  bad "games.sha256 matches games.tsv"
fi

if openssl pkeyutl -verify -pubin -inkey "$root/table.pub" -rawin -in "$root/games.sha256" -sigfile "$root/games.sha256.sig" > /dev/null 2>&1; then
  ok "games.sha256.sig verifies against table.pub"
else
  bad "games.sha256.sig verifies against table.pub"
fi

# --- build.sh & table.jq on fixture --------------------------------------------------------------------------------

jq -r -L "$root" -f "$root/table.jq" "$catalogue" > "$scratch/plain.tsv"
if cmp -s "$scratch/plain.tsv" "$fixture"; then
  ok "the fixture table is what the catalogue gives"
else
  bad "the fixture table is what the catalogue gives"
fi

mkdir "$scratch/build"
export SOURCE_DATE_EPOCH=1700000000
cp "$root/build.sh" "$root/table.jq" "$root/columns.jq" "$scratch/build/"
built=$scratch/build/games.tsv

check_hash() { [ "$(openssl dgst -sha256 -r "$built" | cut -d ' ' -f 1)" = "$(head -n 1 "$scratch/build/games.sha256")" ]; }

if (cd "$scratch/build" && ./build.sh "$catalogue" > "$scratch/build.out" 2>&1) && cmp -s "$built" "$fixture" && check_hash && grep -qx '5 rows' "$scratch/build.out"; then
  ok "build.sh produces the expected table and sha256"
else
  bad "build.sh produces the expected table and sha256" "$(cat "$scratch/build.out" 2>/dev/null)"
fi

if [ "$(tail -n +2 "$scratch/build/games.sha256")" = "$(printf 'signed\t1700000000')" ]; then
  ok "build.sh writes the time to sign on the second line"
else
  bad "build.sh writes the time to sign on the second line" "$(tail -n +2 "$scratch/build/games.sha256")"
fi

cp "$built" "$scratch/first.tsv"
cp "$scratch/build/games.sha256" "$scratch/first.sha256"
if (cd "$scratch/build" && ./build.sh "$catalogue" > /dev/null 2>&1) && cmp -s "$built" "$scratch/first.tsv" \
  && cmp -s "$scratch/build/games.sha256" "$scratch/first.sha256"; then
  ok "building again gives the same table and hash"
else
  bad "building again gives the same table and hash"
fi

# Shrink guard refuses dropping more than a tenth of rows unless ALLOW_SHRINK=true.
jq '.titles |= with_entries(select(.key == "00040000FFF00100"))' "$catalogue" > "$scratch/shrunk.json"
if ! (cd "$scratch/build" && ./build.sh "$scratch/shrunk.json" > /dev/null 2>&1) && cmp -s "$built" "$scratch/first.tsv"; then
  ok "build.sh refuses a table that shrinks by more than a tenth"
else
  bad "build.sh refuses a table that shrinks by more than a tenth"
fi

if (cd "$scratch/build" && ALLOW_SHRINK=true ./build.sh "$scratch/shrunk.json" > /dev/null 2>&1) && check_hash; then
  ok "ALLOW_SHRINK=true accepts a smaller table"
else
  bad "ALLOW_SHRINK=true accepts a smaller table"
fi

# --- syntax & hygiene ----------------------------------------------------------------------------------------------

for script in build.sh tests/run.sh; do
  bash -n "$root/$script" 2> /dev/null && ok "$script is valid bash" || bad "$script is valid bash"
done

[ "$(wc -c < "$root/LICENSE" | tr -d ' ')" = 35149 ] && ok "LICENSE is the GPL-3.0 text" || bad "LICENSE is the GPL-3.0 text"

echo
echo "$passed passed, $failed failed"
[ "$failed" -eq 0 ]
