# World ADM1 regions

First-level subdivisions (states, provinces, regions…) of every country: 3,662 regions in 231 countries. The source is a GADM-based `ADM1.geojson` / `ADM1_shape` in WGS84, whose `NAME_1` column was overwritten with each region's `fid`. The `fid` is the region's id everywhere: in the topojson, the `geo_id` table and uploaded data.

## Geometry

```
./convert.fish path/to/ADM1.geojson
```

This writes `adm1-topo.json`, about 3 MB, with one object, `regions`. It's projected with `d3.geoNaturalEarth2()` like `../maps/world.json`, and simplified for a 960 px wide world map. Copy it to `climate-risk-map/frontend/public/`.

- It reads the geojson, not the shapefile: `shp2json` stops after 536 of the 3,662 shapes.
- It doesn't use `toposimplify -f`, which deletes 108 island regions (Tuvalu, the Cook Islands…) outright. Instead `drop-tiny-islands.js` drops islands under 0.5 px² but always keeps each region's largest polygon.
- `temp-map.ndjson` is about 1.3 GB. Don't commit it.

## Names

```
python3 fetch-names.py path/to/ADM1.dbf > regions.csv
python3 make-country-codes.py regions.csv > country-codes.csv
python3 make-app-files.py regions.csv country-codes.csv adm1-topo.json path/to/climate-risk-map 20261214193000
```

`fetch-names.py` matches each region's `GID_1` to GADM 4.1, reading only the level-1 `.dbf` out of each country's shapefile zip with HTTP range requests (GADM's JSON downloads strip the spaces out of names). On top of GADM it:

- fills in names GADM has as the literal "NA" (England, Cork) and names it cuts off at 32 characters, plus two country names the source cuts off;
- tells repeated names apart: GADM's disputed areas (`Z01`–`Z09`) get "(disputed area Z0n)", and Belarus's two Minsks get their type;
- calls the 4 regions with no name anywhere "Unnamed region": fid 974 (no country; a sliver of Shetland), 1861 (`MHL.19_1`), 2215 (`NLD.14_1`) and 3356 (a polygon in Kyiv, `GID_1` "?").

`make-country-codes.py` gives each country its ISO 3166 numeric code, which is its id in climate-risk-map's `geo_id` table. It reads them from ICU, through the copy of its library that ships with macOS. Kosovo, Northern Cyprus, and Akrotiri and Dhekelia have no ISO numeric code, so they get user-assigned codes from ISO's 900–999 range: 900, 901 and 902.

`make-app-files.py` copies `adm1-topo.json` to climate-risk-map's `frontend/public/`, giving each region its country's id as the property `country` so the map can zoom to a region's country. It also writes the climate-risk-map migration that adds the regions to `geo_id`. Each region's name is stored without its country ("Manitoba"), with the country as its parent geography. The migration also adds the countries that aren't in `geo_id` yet; the ones that are keep their names. Each region's country is the prefix of its `GID_1`. GADM's disputed areas (`Z01`–`Z09`) and the region with `GID_1` "?" take the country GADM lists them under. `make-app-files.py` leaves out fid 974, which has no country: it's a sliver of Shetland, already part of Scotland, that simplification shrinks to a zero-area point.
