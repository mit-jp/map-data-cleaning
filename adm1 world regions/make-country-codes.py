"""Write country-codes.csv: the ISO 3166 numeric code of each country in regions.csv, which is
the country's id in climate-risk-map's geo_id table.

Usage: python3 make-country-codes.py regions.csv > country-codes.csv

Each region's country is the 3-letter prefix of its GID_1 ("AFG.1_1", or "GHA1_2" for Ghana).
The numeric codes come from ICU, through the copy of its library that ships with macOS.
"""

import csv
import ctypes
import re
import sys

# Places with no ISO numeric code get one from ISO 3166's user-assigned range, 900-999.
USER_ASSIGNED = {
    "XKO": 900,  # Kosovo
    "ZNC": 901,  # Northern Cyprus
    "XAD": 902,  # Akrotiri and Dhekelia
}

icu = ctypes.CDLL("/usr/lib/libicucore.dylib")
icu.uregion_getRegionFromCode.restype = ctypes.c_void_p
icu.uregion_getRegionFromCode.argtypes = [ctypes.c_char_p, ctypes.POINTER(ctypes.c_int)]
icu.uregion_getNumericCode.restype = ctypes.c_int32
icu.uregion_getNumericCode.argtypes = [ctypes.c_void_p]


def iso_numeric(alpha3):
    error = ctypes.c_int(0)
    region = icu.uregion_getRegionFromCode(alpha3.encode(), ctypes.byref(error))
    if error.value > 0 or not region:
        return None
    code = icu.uregion_getNumericCode(region)
    return code if code > 0 else None


def country_code(gid_1):
    """The 3-letter country code in a GID_1, or None for GADM's disputed areas (Z01-Z09)."""
    match = re.match(r"[A-Z]{3}", gid_1)
    return match.group() if match and not gid_1.startswith("Z0") else None


if __name__ == "__main__":
    countries = {}
    for row in csv.DictReader(open(sys.argv[1])):
        code = country_code(row["gid_1"])
        if code:
            countries.setdefault(code, row["country"])

    writer = csv.writer(sys.stdout, lineterminator="\n")
    writer.writerow(["code", "iso_numeric", "name"])
    for code, name in sorted(countries.items()):
        numeric = USER_ASSIGNED.get(code) or iso_numeric(code)
        assert numeric, f"no ISO numeric code for {code} ({name})"
        writer.writerow([code, numeric, name])
