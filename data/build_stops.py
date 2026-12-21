#!/usr/bin/env python3
"""Build data/stops.json from CTA's GTFS static feed.

Standard library only. Usage:
    python data/build_stops.py              # download the feed (~100 MB, cached in data/cache/)
    python data/build_stops.py --zip FILE   # use a google_transit.zip you already have

Output (compact, bundled into the relay):
    {
      "bus":   [[stop_id, name, lat, lon], ...],   # stop_id == Bus Tracker stpid
      "train": [[map_id,  name, lat, lon], ...]    # parent station 4xxxx == Train Tracker mapid
    }

CTA GTFS stop_id ranges: bus stops are < 30000, 'L' platforms are 30000-39999
(their parent_station is the station), 'L' parent stations are 40000-49999.
"""

import argparse
import csv
import io
import json
import os
import sys
import urllib.request
import zipfile

FEED_URL = "https://www.transitchicago.com/downloads/sch_data/google_transit.zip"
HERE = os.path.dirname(os.path.abspath(__file__))
CACHE = os.path.join(HERE, "cache", "google_transit.zip")
OUT = os.path.join(HERE, "stops.json")

# Sanity limits: fail loudly instead of shipping a broken stop list.
MIN_BUS, MIN_TRAIN = 8000, 130
# Loose box around the CTA service area.
LAT_RANGE, LON_RANGE = (41.6, 42.2), (-88.0, -87.5)


def download(url, dest):
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    req = urllib.request.Request(url, headers={"User-Agent": "chicago-arrivals-stops-builder"})
    with urllib.request.urlopen(req, timeout=300) as resp, open(dest + ".part", "wb") as f:
        last_modified = resp.headers.get("Last-Modified", "")
        while True:
            chunk = resp.read(1 << 20)
            if not chunk:
                break
            f.write(chunk)
    os.replace(dest + ".part", dest)
    return last_modified


def clean_name(name):
    return " ".join(name.split())


def build(zip_path):
    with zipfile.ZipFile(zip_path) as z:
        with z.open("stops.txt") as raw:
            rows = list(csv.DictReader(io.TextIOWrapper(raw, encoding="utf-8-sig")))

    bus, train = [], []
    for r in rows:
        try:
            sid = int(r["stop_id"])
            lat, lon = round(float(r["stop_lat"]), 5), round(float(r["stop_lon"]), 5)
        except (KeyError, ValueError):
            continue
        if not (LAT_RANGE[0] <= lat <= LAT_RANGE[1] and LON_RANGE[0] <= lon <= LON_RANGE[1]):
            continue
        loc_type = (r.get("location_type") or "0").strip() or "0"
        name = clean_name(r.get("stop_name", ""))
        if sid < 30000 and loc_type == "0":
            bus.append([sid, name, lat, lon])
        elif 40000 <= sid < 50000 and loc_type == "1":
            train.append([sid, name, lat, lon])

    bus.sort()
    train.sort()
    if len(bus) < MIN_BUS or len(train) < MIN_TRAIN:
        sys.exit(f"Refusing to write: only {len(bus)} bus stops and {len(train)} stations found")
    return bus, train


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--zip", help="path to an existing google_transit.zip")
    ap.add_argument("--out", default=OUT)
    args = ap.parse_args()

    if args.zip:
        zip_path, source = args.zip, os.path.basename(args.zip)
    else:
        print(f"Downloading {FEED_URL} ...", file=sys.stderr)
        source = download(FEED_URL, CACHE)
        zip_path = CACHE

    bus, train = build(zip_path)
    # One stop per line: small diffs in the weekly PR, still compact. No
    # timestamp in the file, so the weekly job only opens a PR on real changes.
    lines = ['{"bus":[']
    lines.append(",\n".join(json.dumps(s, ensure_ascii=False, separators=(",", ":")) for s in bus))
    lines.append('],"train":[')
    lines.append(",\n".join(json.dumps(s, ensure_ascii=False, separators=(",", ":")) for s in train))
    lines.append("]}")
    text = "\n".join(lines) + "\n"
    json.loads(text)  # must round-trip
    with open(args.out, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print(f"Wrote {args.out}: {len(bus)} bus stops, {len(train)} 'L' stations, "
          f"{len(text.encode()) // 1024} KB (feed: {source})", file=sys.stderr)


if __name__ == "__main__":
    main()
