#!/usr/bin/env fish

# Usage: ./check-county-ids.fish [--update] [county shapefile] [id list]
#
# Checks that a Census county file has exactly the counties usa.json is built from, which are
# listed in county-ids.tsv (id, then name). Prints every county the file adds or removes and
# exits 1 if there are any. convert.fish gives the counties that changed since the previous map
# a second version in usa.json by hand, so a new change needs the same before the map is rebuilt.
#
# --update rewrites the list from the file, once the change is in the map.

set here (realpath (dirname (status --current-filename)))

argparse update -- $argv
or exit 2
set shapefile $argv[1]
set list $argv[2]
test -n "$shapefile"; or set shapefile $here/source/cb_2025_us_county_500k/cb_2025_us_county_500k.shp
test -n "$list"; or set list $here/county-ids.tsv

if not test -e $shapefile
    echo "No county file at $shapefile" >&2
    exit 2
end

set found (mktemp)
shp2json -n --encoding utf-8 $shapefile |
    ndjson-map '((p) => p.GEOID + "|" + (p.NAMELSAD || p.NAME) + (p.STUSPS ? ", " + p.STUSPS : ""))(d.properties)' |
    string trim -c '"' | string replace '|' \t |
    LC_ALL=C sort >$found
if test (count <$found) -eq 0
    echo "Couldn't read any counties from $shapefile" >&2
    exit 2
end

if set -q _flag_update
    mv $found $list
    echo "Wrote "(count <$list)" counties to $list"
    exit 0
end

if not test -e $list
    echo "No id list at $list" >&2
    exit 2
end

# Compared by id only: a county that's only renamed is still the same county on the map.
set added (LC_ALL=C join -t \t -v 1 $found $list)
set removed (LC_ALL=C join -t \t -v 2 $found $list)
rm $found

if test (count $added $removed) -eq 0
    echo (basename $shapefile)" has the "(count <$list)" counties in "(basename $list)
    exit 0
end

begin
    echo (basename $shapefile)" doesn't have the same counties as "(basename $list)", the counties usa.json is built from."
    if test (count $added) -gt 0
        echo
        echo (count $added)" added (in the Census file, not in the list):"
        printf '  %s\n' (string replace \t ' ' $added)
    end
    if test (count $removed) -gt 0
        echo
        echo (count $removed)" removed (in the list, not in the Census file):"
        printf '  %s\n' (string replace \t ' ' $removed)
    end
    echo
    echo "Data uploaded to climate-risk-map before this change still uses the old ids, so first add"
    echo "the change to the map in convert.fish (see README.md), keeping both the old and the new"
    echo "counties. Only then update the list:"
    echo "  ./check-county-ids.fish --update"
end >&2
exit 1
