#!/usr/bin/env node

// Does `geo2topo -n NAME=FILE | toposimplify -p AREA -f | topoquantize Q` in one process.
//
// Usage: NODE_PATH=$(npm root -g) node topology.cjs regions=temp-map.ndjson 1 1e5 >adm1-topo.json
//
// The same library calls as those three commands, but the full-detail topology is handed from
// one step to the next in memory. Piped, geo2topo has to write it as one JSON string, and for
// this map that's longer than the longest string node can make ("Invalid string length").

const { createReadStream } = require('fs')
const { createInterface } = require('readline')
const { topology } = require('topojson-server')
const {
    presimplify,
    simplify,
    filter,
    filterAttachedWeight,
    planarTriangleArea,
    planarRingArea,
} = require('topojson-simplify')
const { quantize } = require('topojson-client')

const [object, area, quantization] = process.argv.slice(2)
const [name, file] = object.split('=')

// geo2topo -n NAME=FILE
const features = []
createInterface({ input: createReadStream(file), crlfDelay: Infinity })
    .on('line', (line) => line && features.push(JSON.parse(line)))
    .on('close', () => {
        let t = topology({ [name]: { type: 'FeatureCollection', features } }, 0)
        features.length = 0

        // toposimplify -p AREA -f
        t = presimplify(t, planarTriangleArea)
        t = simplify(t, +area)
        t = filter(t, filterAttachedWeight(t, +area, planarRingArea))

        // topoquantize Q
        t = quantize(t, +quantization)

        process.stdout.write(JSON.stringify(t) + '\n')
    })
