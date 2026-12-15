#!/usr/bin/env fish

# Usage: ./convert.fish
#
# Writes usa.json, the US county map, from the Census Bureau's 2025 cartographic boundary files.
# It draws both county vintages that changed since 2017:
#
# - counties:    every county that is the same in both vintages
# - newCounties: Connecticut's planning regions (09110–09190), and Alaska's Chugach (02063) and
#                Copper River (02066)
# - oldCounties: Connecticut's eight counties (09001–09015), and Alaska's Valdez-Cordova (02261)
# - states, nation
#
# The old counties are built from the 2025 shapes, so both vintages share their outlines exactly:
# Valdez-Cordova is Chugach and Copper River merged, and each old Connecticut county is its towns
# merged. The towns come from the same 500k files as the counties, whose borders they share
# vertex for vertex; the 5m files of different years don't line up.

set here (realpath (dirname (status --current-filename)))
cd $here
mkdir -p source temp

set counties cb_2025_us_county_500k
set towns cb_2025_09_cousub_500k
set old_towns cb_2021_09_cousub_500k
for file in GENZ2025/shp/$counties GENZ2025/shp/$towns GENZ2021/shp/$old_towns
    set name (basename $file)
    if not test -e source/$name/$name.shp
        curl -fsSL https://www2.census.gov/geo/tiger/$file.zip -o source/$name.zip
        and unzip -oq source/$name.zip -d source/$name
        or exit 1
    end
end

set projection 'pr.default(d3).scale(1300).translate([487.5, 305])'
function project --inherit-variable here --inherit-variable projection
    geoproject -n -r pr=$here/geo-albers-usa-pr.mjs $projection
end

# American Samoa, Guam and the Northern Mariana Islands are outside the projection.
shp2json -n --encoding utf-8 source/$counties/$counties.shp |
    ndjson-filter '!["60", "66", "69"].includes(d.properties.STATEFP)' |
    ndjson-map 'd.id = d.properties.GEOID, delete d.properties, d' |
    project >temp/all.ndjson

set changed 'd.id.startsWith("09") || ["02063", "02066"].includes(d.id)'
ndjson-filter "!($changed)" <temp/all.ndjson >temp/counties.ndjson
ndjson-filter $changed <temp/all.ndjson >temp/new-counties.ndjson

# Each Connecticut town's old county, from the 2021 towns. Town codes didn't change in 2022.
shp2json -n --encoding utf-8 source/$old_towns/$old_towns.shp |
    ndjson-map '{town: d.properties.COUSUBFP, county: d.properties.STATEFP + d.properties.COUNTYFP}' >temp/old-county-of-town.ndjson
shp2json -n --encoding utf-8 source/$towns/$towns.shp >temp/towns.ndjson
begin
    ndjson-join 'd.properties.COUSUBFP' 'd.town' temp/towns.ndjson temp/old-county-of-town.ndjson |
        ndjson-map 'd[0].id = d[1].county, delete d[0].properties, d[0]' |
        project
    ndjson-filter '["02063", "02066"].includes(d.id)' <temp/all.ndjson |
        ndjson-map 'd.id = "02261", d'
end >temp/old-county-pieces.ndjson
if test (ndjson-filter 'd.id.startsWith("09")' <temp/old-county-pieces.ndjson | count) -ne (count <temp/towns.ndjson)
    echo "Some Connecticut towns have no 2021 county" >&2
    exit 1
end
geo2topo -n pieces=temp/old-county-pieces.ndjson |
    topomerge oldCounties=pieces -k d.id |
    topo2geo oldCounties=- |
    ndjson-split d.features >temp/old-counties.ndjson

geo2topo -n \
    counties=temp/counties.ndjson \
    newCounties=temp/new-counties.ndjson \
    oldCounties=temp/old-counties.ndjson \
    all=temp/all.ndjson |
    topomerge states=all -k 'd.id.slice(0, 2)' |
    topomerge nation=states |
    ndjson-map 'delete d.objects.all, d' |
    # -p 0.5 rather than the usual 1: these 500k shapes have more detail to lose than the 2017
    # us-atlas file the old usa.json came from, and at 1 a state zoomed to fill the map looks
    # visibly coarser than before. At 0.5 it gzips to the same size as the old usa.json.
    toposimplify -p 0.5 -f |
    topoquantize 1e5 >usa.json
