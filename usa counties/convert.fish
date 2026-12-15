#!/usr/bin/env fish

# Usage: ./convert.fish
#
# Writes usa.json, the US county map, from the Census Bureau's 2025 cartographic boundary files.
# Counties change from one Census vintage to the next, and data keeps the ids of its own vintage,
# so "counties" has every version of the counties that changed. Each of those says which vintages
# have it, in its properties:
#
# - since: the first vintage with the county. 2019 for Alaska's Chugach (02063) and Copper River
#          (02066), and 2022 for Connecticut's planning regions (09110–09190)
# - until: the last vintage with the county. 2018 for Valdez-Cordova (02261), and 2021 for
#          Connecticut's eight counties (09001–09015)
#
# A county with neither is in every vintage since 2017. The map also has states and nation.
#
# The replaced counties are built from the 2025 shapes, so both versions share their outlines exactly:
# Valdez-Cordova is Chugach and Copper River merged, and each earlier Connecticut county is its towns
# merged. The towns come from the same 500k files as the counties, whose borders they share
# vertex for vertex; the 5m files of different years don't line up.

set here (realpath (dirname (status --current-filename)))
cd $here
mkdir -p source temp

set counties cb_2025_us_county_500k
set towns cb_2025_09_cousub_500k
set towns2021 cb_2021_09_cousub_500k
for file in GENZ2025/shp/$counties GENZ2025/shp/$towns GENZ2021/shp/$towns2021
    set name (basename $file)
    if not test -e source/$name/$name.shp
        curl -fsSL https://www2.census.gov/geo/tiger/$file.zip -o source/$name.zip
        and unzip -oq source/$name.zip -d source/$name
        or exit 1
    end
end

set projection 'pr.default(d3).scale(1300).translate([487.5, 305])'
function project --inherit-variable here --inherit-variable projection
    geoproject -n -r pr=$here/../maps/geoAlbersUsaPr.js $projection
end

# American Samoa, Guam and the Northern Mariana Islands are outside the projection.
shp2json -n --encoding utf-8 source/$counties/$counties.shp |
    ndjson-filter '!["60", "66", "69"].includes(d.properties.STATEFP)' |
    ndjson-map 'd.id = d.properties.GEOID, delete d.properties, d' |
    project >temp/all.ndjson

# Each Connecticut town's county before 2022, from the 2021 towns. Town codes didn't change in 2022.
shp2json -n --encoding utf-8 source/$towns2021/$towns2021.shp |
    ndjson-map '{town: d.properties.COUSUBFP, county: d.properties.STATEFP + d.properties.COUNTYFP}' >temp/county-of-town-2021.ndjson
shp2json -n --encoding utf-8 source/$towns/$towns.shp >temp/towns.ndjson
begin
    ndjson-join 'd.properties.COUSUBFP' 'd.town' temp/towns.ndjson temp/county-of-town-2021.ndjson |
        ndjson-map 'd[0].id = d[1].county, delete d[0].properties, d[0]' |
        project
    ndjson-filter '["02063", "02066"].includes(d.id)' <temp/all.ndjson |
        ndjson-map 'd.id = "02261", d'
end >temp/replaced-pieces.ndjson
if test (ndjson-filter 'd.id.startsWith("09")' <temp/replaced-pieces.ndjson | count) -ne (count <temp/towns.ndjson)
    echo "Some Connecticut towns have no 2021 county" >&2
    exit 1
end
geo2topo -n pieces=temp/replaced-pieces.ndjson |
    topomerge replaced=pieces -k d.id |
    topo2geo replaced=- |
    ndjson-split d.features >temp/replaced.ndjson

# Each change: the first vintage with the new counties (since), which counties are new (among the 2025
# counties), and which ones they replaced (among the replaced counties built above).
set changes '[
    {since: 2019, isNew: (g) => ["02063", "02066"].includes(g.id), isReplaced: (g) => g.id === "02261"},
    {since: 2022, isNew: (g) => g.id.startsWith("09"), isReplaced: (g) => g.id.startsWith("09")},
]'

# Simplified before the state and nation outlines are built: -f drops only tiny islands that no
# other object uses, so it keeps all of them once they're also part of states and nation.
# -p 0.25 is the threshold of us-atlas's counties-albers-10m, which the previous usa.json came from.
geo2topo -n all=temp/all.ndjson replaced=temp/replaced.ndjson |
    toposimplify -p 0.25 -f |
    ndjson-map "
        ($changes).forEach(({since, isNew, isReplaced}) => {
            d.objects.all.geometries.filter(isNew).forEach((g) => g.properties = {since})
            d.objects.replaced.geometries.filter(isReplaced).forEach((g) => g.properties = {until: since - 1})
        }),
        d.objects.counties = {type: 'GeometryCollection', geometries: [...d.objects.all.geometries, ...d.objects.replaced.geometries]},
        delete d.objects.replaced,
        d" |
    topomerge states=all -k 'd.id.slice(0, 2)' |
    topomerge nation=states |
    ndjson-map 'delete d.objects.all, d' |
    topoquantize 1e5 >usa.json
