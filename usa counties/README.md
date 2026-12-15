# US counties

`usa.json` is climate-risk-map's US county map (`frontend/public/usa.json`), rebuilt from the Census Bureau's 2025 [cartographic boundary files](https://www.census.gov/geographies/mapping-files/time-series/geo/cartographic-boundary.html). The previous map was the 2017 us-atlas `counties-10m`.

```
./convert.fish
```

The script downloads its sources into `source/` (about 12 MB; `.gitignore` leaves them out) and writes `usa.json`. Copy that to climate-risk-map's `frontend/public/`.

## Two county vintages

Only two states' counties changed between 2017 and 2025:

- Alaska split Valdez-Cordova (02261) into Chugach (02063) and Copper River (02066) in the 2019 Census vintage.
- Connecticut replaced its 8 counties (09001–09015) with 9 planning regions (09110–09190) in the 2022 vintage.

Data uploaded before then uses the earlier ids, so `usa.json` has both versions. `counties2022` is named after the first vintage with all of its counties, and `counties2018` after the last vintage with all of its counties:

| object | what | vintages |
|---|---|---|
| `counties` | the 3,214 counties that are the same in both | 2017 (the previous map) to 2025 |
| `counties2018` | the 8 CT counties and 02261 | CT's counties through 2021, Valdez-Cordova through 2018; 2018 is the last vintage with both |
| `counties2022` | the 9 CT planning regions, 02063 and 02066 | CT's planning regions from 2022, Chugach and Copper River from 2019; both together from 2022 |
| `states`, `nation` | as before | |

The frontend picks a version for each of the two states on its own: the 2022 counties if the data has any of them, or else the 2018 ones. So data from the 2019–2021 vintages, with Chugach and Copper River but CT's counties, draws too.

The 2018 counties are built from the 2025 shapes: Valdez-Cordova is Chugach and Copper River merged, and each 2018 CT county is its towns merged. So both vintages use the same lines for Connecticut's state line and for the outline around Valdez-Cordova (its coast and its borders with neighboring Alaska counties), and inside Connecticut they share every stretch where a county line and a planning-region line follow the same town boundary. Only the remaining interior lines differ: 12 lines that only the 2018 CT counties use, and the planning-region lines and the Chugach–Copper River line that only the 2022 counties use. Census town codes didn't change in 2022, so the 2021 town file says which county each 2025 town was in before then. The towns come from the same 500k release as the counties, whose borders they share vertex for vertex. Mixing years doesn't work: the 2021 and 2025 county files were generalized separately, and only 84 counties have the same vertices in both.

## When the Census changes counties again

`county-ids.tsv` lists the 3,235 counties of the 2025 county file, the ones the map is built from (including the three territories the projection leaves out).

```
./check-county-ids.fish [county shapefile]
```

compares a Census county file (by default the 2025 one in `source/`) with that list. It prints every county the file adds or removes and exits 1 if there are any. Run it before building the map from a newer Census vintage: `convert.fish` gives each changed county a second version by hand, so a change it doesn't know about would drop the old counties from the map, and data that uses their ids would stop drawing. Add the change to `convert.fish` first, then update the list with `./check-county-ids.fish --update`.

## Projection and simplification

It's projected with `../maps/geoAlbersUsaPr.js` (`geoAlbersUsa` plus a Puerto Rico inset) at `.scale(1300).translate([487.5, 305])`, as the previous map was, so the climate-risk-map overlays still line up. American Samoa, Guam and the Northern Mariana Islands fall outside the projection and are left out, as before.

It's simplified with `toposimplify -p 0.25 -f`, the same settings as us-atlas's `counties-albers-10m`, which the previous map came from. So each state has about as many points as before, and the file is 721 KB, or 244 KB gzipped (the previous map: 707 KB and 239 KB). The simplifying happens before the state and nation outlines are built. `-f` drops islands smaller than 0.25 px² only if no other object uses them, and once the outlines exist every island is part of them, so none would be dropped. That left about 1,200 invisible islands in the file, using a tenth of its points.
