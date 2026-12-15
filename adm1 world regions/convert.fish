#!/usr/bin/env fish

# Usage: ./convert.fish path/to/ADM1.geojson
#
# Projects with the same d3.geoNaturalEarth2() projection as the world map (../maps/world.json),
# uses each region's fid as its id, and drops every other property: region names live in the
# geo_id table instead.
#
# Reads the geojson rather than the shapefile: shp2json stops after 536 of the 3662 shapes.
# The geojson has one feature per line, so turning it into ndjson (and streaming the 1.4 GB file
# instead of loading it whole) only needs the trailing commas stripped.

set here (dirname (status --current-filename))

grep '^{ *"type": *"Feature"' $argv[1] |
    sed 's/,$//' |
    geoproject -n 'd3.geoNaturalEarth2()' |
    ndjson-map 'd.id = d.properties.fid, d.properties = {}, d' |
    # Drop islands under 0.5 px², but keep every region's largest polygon (see the script).
    node $here/drop-tiny-islands.js 0.5 >temp-map.ndjson

# The source has tens of millions of points, more than the default node heap can hold.
set -x NODE_OPTIONS --max-old-space-size=24000
# Same as `geo2topo -n regions=temp-map.ndjson | toposimplify -p 1 -f | topoquantize 1e5`, like
# the other maps, but in one process: piped, geo2topo can't write a topology this big.
# `-f` drops island regions that are all under 1 px² (Tuvalu, the Cook Islands, ...).
NODE_PATH=(npm root -g) node $here/topology.cjs regions=temp-map.ndjson 1 1e5 >adm1-topo.json
