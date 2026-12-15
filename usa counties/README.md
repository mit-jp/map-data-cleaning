# US counties

`usa.json` is climate-risk-map's US county map (`frontend/public/usa.json`), rebuilt from the Census Bureau's 2025 [cartographic boundary files](https://www.census.gov/geographies/mapping-files/time-series/geo/cartographic-boundary.html). The previous map was the 2017 us-atlas `counties-10m`.

```
./convert.fish
```

The script downloads its sources into `source/` (about 12 MB; `.gitignore` leaves them out) and writes `usa.json`. Copy that to climate-risk-map's `frontend/public/`.

## Counties that change

Counties change from one Census vintage to the next, and data keeps the ids of its own vintage. So `usa.json` has every version of the counties that changed, one object per change, named after the state and the first vintage with the new counties. The counties they replaced are in an object of the same name with `Before` in it:

| object | what | vintages |
|---|---|---|
| `counties` | the 3,214 counties that haven't changed | 2017 (the previous map) to 2025 |
| `akBefore2019` | Valdez-Cordova (02261) | through 2018 |
| `ak2019` | Chugach (02063) and Copper River (02066), which Valdez-Cordova split into | from 2019 |
| `ctBefore2022` | Connecticut's 8 counties (09001–09015) | through 2021 |
| `ct2022` | Connecticut's 9 planning regions (09110–09190) | from 2022 |
| `states`, `nation` | as before | |

The frontend finds the versions by these names, and for each state draws the one that the data's ids belong to. So data from the 2019–2021 vintages, with Chugach and Copper River but Connecticut's counties, draws too.

To add a change, add a line to `changes` in `convert.fish` (say `ak2030`) and build the counties it replaced into `temp/replaced.ndjson`. If the state already has a change, the new object holds all of that state's counties that have ever changed, as they are from that vintage on, and there's no new `Before` object: the state's versions are then `akBefore2019`, `ak2019` and `ak2030`.

The replaced counties are built from the 2025 shapes: Valdez-Cordova is Chugach and Copper River merged, and each earlier CT county is its towns merged. So both versions use the same lines for Connecticut's state line and for the outline around Valdez-Cordova (its coast and its borders with neighboring Alaska counties), and inside Connecticut they share every stretch where a county line and a planning-region line follow the same town boundary. Only the remaining interior lines differ: 12 lines that only the earlier CT counties use, and the planning-region lines and the Chugach–Copper River line that only the newer counties use. Census town codes didn't change in 2022, so the 2021 town file says which county each 2025 town was in before then. The towns come from the same 500k release as the counties, whose borders they share vertex for vertex. Mixing years doesn't work: the 2021 and 2025 county files were generalized separately, and only 84 counties have the same vertices in both.

## Projection and simplification

It's projected with `../maps/geoAlbersUsaPr.js` (`geoAlbersUsa` plus a Puerto Rico inset) at `.scale(1300).translate([487.5, 305])`, as the previous map was, so the climate-risk-map overlays still line up. American Samoa, Guam and the Northern Mariana Islands fall outside the projection and are left out, as before.

It's simplified with `toposimplify -p 0.25 -f`, the same settings as us-atlas's `counties-albers-10m`, which the previous map came from. So each state has about as many points as before, and the file is 721 KB, or 244 KB gzipped (the previous map: 707 KB and 239 KB). The simplifying happens before the state and nation outlines are built. `-f` drops islands smaller than 0.25 px² only if no other object uses them, and once the outlines exist every island is part of them, so none would be dropped. That left about 1,200 invisible islands in the file, using a tenth of its points.
