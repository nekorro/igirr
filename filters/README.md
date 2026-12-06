# Bundled 1G1R filters

[Coverage](coverage.tsv) lists all 52 system entries. A `verified` row has a corresponding `<ID>.dat`. `Matches` counts entries matched by igirr against the catalog snapshot used to build the file, not ROMs downloaded or verified by checksum. An `omitted` row has no bundled filter; you can still browse that system or import your own DAT.

## What the filters select

For each eligible title, Igir 5.8.1 selected one available release using No-Intro Parent/Clone relationships, preferring **USA → World → Japan → Europe**, then newer revisions. Other regions were not included. Selection excludes releases tagged as non-retail, unlicensed, BIOS, bad dumps, aftermarket or homebrew, plus recognizable multicarts, compilations and some later reissues by name. Untagged releases and clones not linked in the source DAT are not guaranteed to be excluded.

The inputs were No-Intro DATs ([data usage terms](https://datomatic.no-intro.org/terms.html)) from the [Parent/Clone mirror](https://github.com/hugo19941994/auto-datfile-generator), matched against December 6, 2026 Archive.org cartridge catalog snapshots. Before running Igir `fixdat` with an empty input, only unambiguous single-file candidates present in the relevant catalog were kept; explicit clone groups were preserved. Exact titles were preferred; a unique match without a language tag was accepted when unambiguous. The published Logiqx files contain only selected names and exact catalog filenames, not the original DAT checksums, game binaries or archive listings. Titles and trademarks belong to their respective owners.

There is no verified cross-region Parent/Clone mapping for the shipped disc and special collection sources. Some cartridge DATs have no explicit clone links or no eligible matching result under these rules. Changes to outside catalogs may reduce matches after publication.
