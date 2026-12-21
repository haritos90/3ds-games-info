# The games table from the games catalogue: a header line, then one row per base title (game, Virtual Console
# game, demo or DSiWare) and one per group of updates and DLC without a base title, sorted by title.

include "columns";

# The keys of a vocabulary that any of the words names.
def pick($vocabulary):
  . as $words | [$vocabulary | to_entries[] | select(any(.value[]; IN($words[]))) | .key] | join("|");

# A 16-bit title version as major.minor.micro.
def version:
  if . < 0 or . >= 65535 then error("version out of range: \(.)")
  else "\(. / 1024 | floor).\(. / 16 | floor % 64).\(. % 16)" end;

# The newest version among the titles with these IDs.
def newest($titles):
  [$titles[.[]] // empty | .latest_version.raw] | if length == 0 then "" else max | version end;

# Days from 1970-01-01 to a day written YYYY-MM-DD.
def days:
  if . == null or . == "" then ""
  else (. + "T00:00:00Z" | fromdate) as $seconds
    | if ($seconds | todate[:10]) == . then $seconds / 86400 | tostring else error("not a day: \(.)") end
  end;

# What 3dsdb says about a title; nothing when its record describes another release.
def facts:
  if any(.quality_flags[]; . == "product_serial_sources_disagree") then {} else .metadata_3dsdb // {} end;

def base_row($titles):
  .value as $title
  | ($title | facts) as $facts
  | ($facts.languages // []) as $spoken
  | [ .key, $title.kind,
      ($title.relationships.updates | newest($titles)), ($title.relationships.dlc | newest($titles)),
      ($facts.release_date_on_eshop | days),
      (($facts.genres // []) | pick(genres)), (($facts.features // []) | pick(features)),
      (languages | map(select(IN($spoken[]))) | join("|")),
      ([$facts.platform_name] | pick(platforms)),
      ($title.name | clean), ($facts.publisher | clean), ($title.product_code | product) ];

# One row for the updates and DLC that share their last eight ID digits, named for the first of them.
def addon_row($titles):
  (map(select(.value.kind == "update").key)) as $updates
  | (map(select(.value.kind == "dlc").key)) as $dlcs
  | ($updates + $dlcs)[0] as $first
  | [ $first, "addon", ($updates | newest($titles)), ($dlcs | newest($titles)), "", "", "", "", "",
      ($titles[$first].name | clean), "", "" ];

# group_by keeps the catalogue's order inside a group.
def addon_rows($titles):
  [to_entries[] | select((.value.kind | IN("update", "dlc")) and (.value.relationships.base_titles | length == 0))]
  | group_by(.key[8:])[] | addon_row($titles);

.titles as $titles
| [ ($titles | to_entries[] | select(.value.kind | IN("game", "virtual_console", "demo", "dsiware"))
    | base_row($titles)),
    ($titles | addon_rows($titles)) ]
| if (map(.[0][8:]) | unique | length) != length then error("two titles share their last eight digits") else . end
| sort_by(.[0])
| columns, .[] | join("\t")
