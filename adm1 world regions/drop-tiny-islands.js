#!/usr/bin/env node

// Reads projected newline-delimited GeoJSON features on stdin and drops polygons smaller than
// MIN_AREA square pixels, except each feature's largest polygon. Tiny islands are invisible at the
// map's scale but each one costs several points in the topojson. Unlike `toposimplify -f`, this
// never removes a region entirely: island regions (Tuvalu, the Cook Islands, ...) keep their
// largest island so they can still show data.

import { createInterface } from 'readline'

const MIN_AREA = Number(process.argv[2] ?? 1)

const ringArea = (ring) => {
    let area = 0
    for (let i = 0, n = ring.length - 1; i < n; i++) {
        area += ring[i][0] * ring[i + 1][1] - ring[i + 1][0] * ring[i][1]
    }
    return Math.abs(area / 2)
}

const lines = createInterface({ input: process.stdin, crlfDelay: Infinity })
for await (const line of lines) {
    if (!line) continue
    const feature = JSON.parse(line)
    const geometry = feature.geometry
    if (geometry?.type === 'MultiPolygon') {
        const areas = geometry.coordinates.map((polygon) => ringArea(polygon[0]))
        const largest = areas.indexOf(Math.max(...areas))
        const kept = geometry.coordinates.filter((_, i) => i === largest || areas[i] >= MIN_AREA)
        feature.geometry =
            kept.length === 1
                ? { type: 'Polygon', coordinates: kept[0] }
                : { type: 'MultiPolygon', coordinates: kept }
    }
    process.stdout.write(JSON.stringify(feature) + '\n')
}
