#!/usr/bin/env fish

# Usage: ./convert.fish
#
# Writes usa.json, the US county map, from the Census Bureau's 2025 cartographic boundary files.
# Counties change from one Census vintage to the next, and data keeps the ids of its own vintage,
# so the map has each version of the counties that changed:
#
# - counties:     every county that hasn't changed since the 2018 vintage
# - ak2019:       Alaska's Chugach (02063) and Copper River (02066), new in the 2019 vintage
# - akBefore2019: Valdez-Cordova (02261), which they replaced
# - ct2022:       Connecticut's planning regions (09110–09190), new in the 2022 vintage
# - ctBefore2022: Connecticut's eight counties (09001–09015), which they replaced
# - states, nation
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

# The counties of each change, named after their state and the first vintage that has them. The
# counties they replaced go in an object of the same name with "Before" in it (akBefore2019), and
# the rest of the counties in "counties".
set changes '{
    ak2019: (g) => ["02063", "02066"].includes(g.id),
    ct2022: (g) => g.id.startsWith("09"),
}'

# Simplified before the state and nation outlines are built: -f drops only tiny islands that no
# other object uses, so it keeps all of them once they're also part of states and nation.
# -p 0.25 is the threshold of us-atlas's counties-albers-10m, which the previous usa.json came from.
geo2topo -n all=temp/all.ndjson before=temp/replaced.ndjson |
    toposimplify -p 0.25 -f |
    ndjson-map "
        ((changes, pick) => (
            Object.entries(changes).forEach(([name, isNew]) => {
                d.objects[name] = pick(d.objects.all, isNew)
                const state = d.objects[name].geometries[0].id.slice(0, 2)
                d.objects[name.replace(/\\d+/, 'Before\$&')] = pick(d.objects.before, (g) => g.id.startsWith(state))
            }),
            d.objects.counties = pick(d.objects.all, (g) => !Object.values(changes).some((isNew) => isNew(g))),
            delete d.objects.before,
            d
        ))($changes, (object, keep) => ({type: 'GeometryCollection', geometries: object.geometries.filter(keep)}))" |
    topomerge states=all -k 'd.id.slice(0, 2)' |
    topomerge nation=states |
    ndjson-map 'delete d.objects.all, d' |
    topoquantize 1e5 >usa.json
