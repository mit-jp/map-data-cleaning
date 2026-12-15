#!/usr/bin/env fish

# Somaliland has no ISO 3166 code: ISO, the UN and most data sources count it as part of
# Somalia, and so do the ADM1 regions. Merge its shape into Somalia's so the map colors it
# with Somalia's data.
topomerge somalia=countries -f 'd.id === "706" || d.properties.name === "Somaliland"' <world-unprojected.json |
    ndjson-map 'merged = d.objects.somalia.geometries[0], countries = d.objects.countries, countries.geometries = countries.geometries.filter(g => g.properties.name !== "Somaliland").map(g => g.id === "706" ? Object.assign({}, g, {type: merged.type, arcs: merged.arcs}) : g), delete d.objects.somalia, d' |
    topo2geo countries.json
# Kosovo and Northern Cyprus have no ISO 3166 numeric code, so world-unprojected.json gives
# them no id. Give them the codes climate-risk-map's geo_id table uses for them: ISO leaves
# 900-999 to its users (see ../adm1 world regions/country-codes.csv).
ndjson-cat countries.json |
    ndjson-map 'd.features.forEach(f => f.id = f.id || {"Kosovo": "900", "N. Cyprus": "901"}[f.properties.name]), d' |
    geoproject 'd3.geoNaturalEarth2()' >temp-countries.json
geo2topo countries=temp-countries.json |
    toposimplify -p 1 -f |
    topoquantize 1e5 >world.json
