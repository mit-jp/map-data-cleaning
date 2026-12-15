#!/usr/bin/env fish

topo2geo countries.json <world-unprojected.json
# Kosovo and Northern Cyprus have no ISO 3166 numeric code, so world-unprojected.json gives
# them no id. Give them the codes climate-risk-map's geo_id table uses for them: ISO leaves
# 900-999 to its users (see ../adm1 world regions/country-codes.csv).
ndjson-cat countries.json |
    ndjson-map 'd.features.forEach(f => f.id = f.id || {"Kosovo": "900", "N. Cyprus": "901"}[f.properties.name]), d' |
    geoproject 'd3.geoNaturalEarth2()' >temp-countries.json
geo2topo countries=temp-countries.json |
    toposimplify -p 1 -f |
    topoquantize 1e5 >world.json
