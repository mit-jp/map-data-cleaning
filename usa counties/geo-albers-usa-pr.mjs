// Lets geoproject use ../maps/geoAlbersUsaPr.js, the projection usa.json has always used:
// geoAlbersUsa plus a Puerto Rico inset. That file isn't a module and expects a global d3, so
// this runs it with geoproject's d3 passed in:
//
//   geoproject -r pr=geo-albers-usa-pr.mjs 'pr.default(d3).scale(1300).translate([487.5, 305])'
import { readFileSync } from 'fs'

const source = readFileSync(new URL('../maps/geoAlbersUsaPr.js', import.meta.url), 'utf8')

export default (d3) => new Function('d3', `${source}\nreturn geoAlbersUsaPr()`)(d3)
