# 3ds-games-info

A compact table of Nintendo 3DS games, demos, DSiWare, and Virtual Console titles. For each title it stores the latest update and DLC versions, release date, genres, features, languages, platform, publisher, and product code — letting a console or tool check for updates and display metadata without querying external sites per title. Metadata only; no ROMs, CIAs, or artwork are included.

## The table

[`games.tsv`](games.tsv) has one sorted line per title (header on line 1).

| Column | Holds |
| --- | --- |
| `title` | 16-digit uppercase hex Title ID |
| `kind` | `game`, `virtual_console`, `demo`, `dsiware`, or `addon` (update/DLC without a base title) |
| `update` | Latest update version (`major.minor.micro`, e.g. `1.2.0`) |
| `dlc` | Latest DLC version (`major.minor.micro`) |
| `released` | eShop release date as days since `1970-01-01` |
| `genres` | Genre keys joined by `\|` (e.g. `action\|puzzle`) |
| `features` | Feature keys joined by `\|` (e.g. `online\|streetpass`) |
| `languages` | Language codes joined by `\|` (e.g. `en\|fr`) |
| `platform` | Platform key (e.g. `card_download`, `snes`) |
| `name` | Title name |
| `publisher` | Publisher name as listed by the source |
| `product` | Product code (e.g. `CTR-P-AKDE`; last letter indicates region) |

Table legend:
- Empty means unknown or none.
- Allowed keys are defined in [`columns.jq`](columns.jq) / [`table.jq`](table.jq).
- Versions use the 16-bit title version reported by the console, formatted as `major.minor.micro`.
- An update's or DLC's Title ID differs from its base game only in the first 8 hex digits, so matching the last 8 digits finds the row.

## Verifying updates

- [`games.sha256`](games.sha256) holds two lines: the SHA-256 of `games.tsv` (if it hasn't changed, the table hasn't changed), then `signed`, a tab, and the time the table was made, in seconds since `1970-01-01` UTC.
- [`games.sha256.sig`](games.sha256.sig) is its Ed25519 signature, verified with [`table.pub`](table.pub).

```sh
openssl pkeyutl -verify -pubin -inkey table.pub -rawin -in games.sha256 -sigfile games.sha256.sig
test "$(openssl dgst -sha256 -r games.tsv | cut -d ' ' -f 1)" = "$(head -n 1 games.sha256)" && echo hash ok
```

## Credits

- **3dsdb** (<https://github.com/ghost-land/3dsdb>, GPL-3.0) — eShop release dates, genres, features, languages, platforms, and publishers (transformed into fixed keys and compact rows; descriptions and artwork omitted; submit metadata fixes upstream there).
- **External title listings** — Title IDs, kinds, names, product codes, and latest update/DLC version numbers.

Game titles and publisher names are used solely for identification and belong to their respective owners.

## License

Table and scripts are licensed under GPL-3.0 ([`LICENSE`](LICENSE)).
