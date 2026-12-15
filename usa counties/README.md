# US counties

`usa.json` is climate-risk-map's US county map (`frontend/public/usa.json`), rebuilt from the Census Bureau's 2025 [cartographic boundary files](https://www.census.gov/geographies/mapping-files/time-series/geo/cartographic-boundary.html). The previous map was the 2017 us-atlas `counties-10m`.

```
./convert.fish
```

The script downloads its sources into `source/` (about 12 MB; `.gitignore` leaves them out) and writes `usa.json`. Copy that to climate-risk-map's `frontend/public/`.

## Two county vintages

Only two states' counties changed between 2017 and 2025:

- Connecticut replaced its 8 counties (09001–09015) with 9 planning regions (09110–09190) in 2022.
- Alaska split Valdez-Cordova (02261) into Chugach (02063) and Copper River (02066) in 2019.

Data uploaded before then uses the old ids, so `usa.json` has both:

| object | what |
|---|---|
| `counties` | the 3,214 counties that are the same in both vintages |
| `newCounties` | the 9 CT planning regions, 02063 and 02066 |
| `oldCounties` | the 8 old CT counties and 02261 |
| `states`, `nation` | as before |

The frontend draws each state's new counties if the data has any of them, or else its old ones. The old counties are built from the 2025 shapes: Valdez-Cordova is Chugach and Copper River merged, and each old CT county is its towns merged. So both vintages use the same lines for Connecticut's state line and for the outline around Valdez-Cordova (its coast and its borders with neighboring Alaska counties), and inside Connecticut they share every stretch where an old county line and a planning-region line follow the same town boundary. Only the remaining interior lines differ: 12 lines that only the old CT counties use, and the planning-region lines and the Chugach–Copper River line that only the new counties use. Census town codes didn't change in 2022, so the 2021 town file says which old county each 2025 town was in. The towns come from the same 500k release as the counties, whose borders they share vertex for vertex. Mixing years doesn't work: the 2021 and 2025 county files were generalized separately, and only 84 counties have the same vertices in both.

## Projection and simplification

It's projected with `../maps/geoAlbersUsaPr.js` (`geoAlbersUsa` plus a Puerto Rico inset) at `.scale(1300).translate([487.5, 305])`, as the old map was, so the climate-risk-map overlays still line up. `geo-albers-usa-pr.mjs` loads that file for `geoproject`. American Samoa, Guam and the Northern Mariana Islands fall outside the projection and are left out, as before.

It's simplified with `toposimplify -p 0.5` instead of the usual 1. With 1, a state zoomed to fill the map looks coarser than the old map. With 0.5, it's 722 KB, or 239 KB gzipped, the same gzipped size as the old map.
