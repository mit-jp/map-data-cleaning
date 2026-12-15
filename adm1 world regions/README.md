# World ADM1 regions

First-level subdivisions (states, provinces, regions…) of every country: 3,662 regions in 231 countries. The source is the `ADM_1` layer of [GADM 4.1](https://gadm.org/download_world.html), exported from QGIS to `ADM1.geojson` and `ADM1_shape/ADM1.shp` in WGS84, with its `NAME_1` column overwritten by each region's `fid`. The `fid` is the region's id everywhere: in the topojson, the `geo_id` table and uploaded data.

## Source data

The source files are 1.4 GB (`ADM1.geojson`) and 700 MB (`ADM1_shape/`), so they aren't committed: `.gitignore` leaves them out. To get them, download GADM 4.1 [as six layers in one GeoPackage](https://geodata.ucdavis.edu/gadm/gadm4.1/gadm_410-levels.zip) (2.7 GB zip), open its `ADM_1` layer in QGIS and export it as GeoJSON and as a shapefile. QGIS keeps each feature's GeoPackage `fid` as a property. GADM's data is free for academic and other non-commercial use; see its [license](https://gadm.org/license.html).

## Geometry

```
./convert.fish path/to/ADM1.geojson
```

This writes `adm1-topo.json`, about 1 MB, with one object, `regions`. It's projected with `d3.geoNaturalEarth2()` like `../maps/world.json`, and simplified for a 960 px wide world map. `make-app-files.py` copies it to climate-risk-map.

- It reads the geojson, not the shapefile: `shp2json` stops after 536 of the 3,662 shapes.
- `topology.cjs` does `geo2topo -n | toposimplify -p 1 -f | topoquantize 1e5`, like the other maps, in one process. Piped, `geo2topo` fails with "Invalid string length": the topology is too big to write as one string.
- `-f` leaves out 220 island regions whose islands are all under 1 px² (Tuvalu, the Cook Islands, the Azores…). They're still in the `geo_id` table, so data for them can be uploaded and downloaded; the map can show them as dots later.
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

`make-app-files.py` copies `adm1-topo.json` to climate-risk-map's `frontend/public/`. It also writes the climate-risk-map migration that adds the regions to `geo_id`. Each region's name is stored without its country ("Manitoba"), with the country as its parent geography. The migration also adds the countries that aren't in `geo_id` yet; the ones that are keep their names. Each region's country is the prefix of its `GID_1`. GADM's disputed areas (`Z01`–`Z09`) and the region with `GID_1` "?" take the country GADM lists them under. `make-app-files.py` leaves out fid 974, which has no country: it's a sliver of Shetland, already part of Scotland, that simplification shrinks to a zero-area point.
