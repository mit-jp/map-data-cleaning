"""Write regions.csv: one row per ADM1 region, with its fid (the id in adm1-topo.json) and name.

Usage: python3 fetch-names.py path/to/ADM1.dbf > regions.csv

The source's NAME_1 column was overwritten with the fid, so the names come from GADM 4.1 instead,
matched on GID_1. GADM's per-country JSON downloads strip the spaces from names ("BuenosAires"),
so this reads the level-1 .dbf out of each country's shapefile zip, fetching only that file's
bytes with HTTP range requests rather than the whole zip.
"""

import collections
import concurrent.futures
import csv
import io
import re
import struct
import sys
import urllib.request
import zipfile

GADM_URL = "https://geodata.ucdavis.edu/gadm/gadm4.1/shp/gadm41_{}_shp.zip"

NAME_OVERRIDES = {
    # GADM has the literal name "NA" for these. Only regions whose name is certain are listed.
    "GBR.1_1": "England",  # the UK's other three constituent countries are named
    "IRL.4_1": "Cork",  # VARNAME_1 "Corcaigh", HASC_1 IE.CK
    # GADM cuts names off at 32 characters.
    "CHL.1_1": "Aysén del General Carlos Ibáñez del Campo",
    "CHL.8_1": "Libertador General Bernardo O'Higgins",
    "ETH.10_1": "Southern Nations, Nationalities and Peoples",
    "GRC.7_1": "Peloponnese, Western Greece and the Ionian",
    "GRL.2_1": "Northeast Greenland National Park",
    "MAR.7_1": "Laâyoune - Boujdour - Sakia El Hamra",
    "PAK.3_1": "Federally Administered Tribal Areas",
    "TJK.5_1": "Districts of Republican Subordination",
}
# The source's COUNTRY column is cut off at 32 characters too.
COUNTRY_OVERRIDES = {
    "UMI": "United States Minor Outlying Islands",
    "SHN": "Saint Helena, Ascension and Tristan da Cunha",
}


class HttpFile(io.RawIOBase):
    """A seekable, read-only file over HTTP range requests."""

    def __init__(self, url):
        self.url = url
        self.pos = 0
        head = urllib.request.Request(url, method="HEAD")
        self.size = int(urllib.request.urlopen(head, timeout=60).headers["Content-Length"])

    def seekable(self):
        return True

    def readable(self):
        return True

    def tell(self):
        return self.pos

    def seek(self, offset, whence=0):
        self.pos = {0: offset, 1: self.pos + offset, 2: self.size + offset}[whence]
        return self.pos

    def readinto(self, buffer):
        if self.pos >= self.size or len(buffer) == 0:
            return 0
        end = min(self.pos + len(buffer), self.size) - 1
        request = urllib.request.Request(self.url, headers={"Range": f"bytes={self.pos}-{end}"})
        data = urllib.request.urlopen(request, timeout=120).read()
        buffer[: len(data)] = data
        self.pos += len(data)
        return len(data)


def read_dbf(raw):
    count, header_length, record_length = struct.unpack("<IHH", raw[4:12])
    fields = []
    offset = 32
    while raw[offset] != 0x0D:
        descriptor = raw[offset : offset + 32]
        fields.append((descriptor[:11].split(b"\0")[0].decode(), descriptor[16]))
        offset += 32
    rows = []
    for i in range(count):
        record = raw[header_length + i * record_length : header_length + (i + 1) * record_length]
        position = 1  # skip the deletion flag
        row = {}
        for name, length in fields:
            row[name] = record[position : position + length].decode("utf-8", "replace").strip()
            position += length
        rows.append(row)
    return rows


def gadm_names(country, attempts=4):
    """GADM's server sometimes cuts range requests short, so retry until the dbf parses."""
    for attempt in range(attempts):
        try:
            with zipfile.ZipFile(io.BufferedReader(HttpFile(GADM_URL.format(country)), 1 << 20)) as z:
                return {row["GID_1"]: row["NAME_1"] for row in read_dbf(z.read(f"gadm41_{country}_1.dbf"))}
        except Exception as error:
            if attempt == attempts - 1:
                raise RuntimeError(f"Couldn't read GADM names for {country}") from error


def main():
    regions = read_dbf(open(sys.argv[1], "rb").read())
    # Z01-Z09 are GADM's disputed areas: their regions are in the claimant country's file.
    countries = sorted({r["GID_0"] for r in regions if r["GID_0"] != "NA" and not re.fullmatch(r"Z\d\d", r["GID_0"])})
    names = {}
    with concurrent.futures.ThreadPoolExecutor(12) as pool:
        for country_names in pool.map(gadm_names, countries):
            names.update(country_names)

    missing = [r["GID_1"] for r in regions if r["GID_1"] not in names and r["GID_1"] not in ("NA", "?")]
    if missing:
        sys.exit(f"No GADM name for {len(missing)} regions: {missing[:20]}")

    rows = []
    for r in regions:
        gid = r["GID_1"]
        name = NAME_OVERRIDES.get(gid, names.get(gid, "NA"))
        country = COUNTRY_OVERRIDES.get(r["GID_0"], r["COUNTRY"])
        rows.append({"fid": int(r["fid"]), "gid": gid, "country": country, "type": r["TYPE_1"], "name": name})

    # Some names repeat within a country: GADM's disputed areas (GID_1 Z01-Z09) share their
    # claimant region's name, and Belarus has both a Minsk city and a Minsk oblast.
    disputed = lambda row: re.match(r"Z\d\d\.", row["gid"]) is not None
    repeats = collections.Counter((row["country"], row["name"]) for row in rows if not disputed(row))
    for row in rows:
        if row["name"] in ("NA", "?", ""):
            row["name"] = "Unnamed region" if row["country"] in ("NA", "?") else f"Unnamed region ({row['gid']})"
        elif disputed(row):
            row["name"] += f" (disputed area {row['gid'][:3]})"
        elif repeats[(row["country"], row["name"])] > 1:
            row["name"] += f" ({row['type']})"
        if row["country"] in ("NA", "?"):
            row["country"] = ""

    writer = csv.writer(sys.stdout)
    writer.writerow(["fid", "gid_1", "name", "country"])
    for row in sorted(rows, key=lambda row: row["fid"]):
        writer.writerow([row["fid"], row["gid"], row["name"], row["country"]])


main()
