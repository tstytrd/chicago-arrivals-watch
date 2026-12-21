# data

`stops.json` is the CTA stop list the relay uses to find nearby stops. It is
built from CTA's public [GTFS feed](https://www.transitchicago.com/developers/gtfs/)
and committed so the relay can bundle it.

```
{"bus":   [[stop_id, name, lat, lon], ...],
 "train": [[map_id,  name, lat, lon], ...]}
```

- **Bus:** GTFS `stop_id` below 30000. This is the same number as the Bus Tracker `stpid`.
- **'L':** GTFS parent stations, `stop_id` 40000–49999. This is the same number as the Train Tracker `mapid`.
  The 3xxxx platform stops are skipped.

## Rebuild

```bash
python data/build_stops.py            # downloads the feed (~100 MB) into data/cache/ (gitignored)
python data/build_stops.py --zip google_transit.zip   # or use a copy you already have
```

The script only needs Python 3's standard library. It refuses to write a list
that looks broken (too few stops).

A GitHub Action ([refresh-stops.yml](../.github/workflows/refresh-stops.yml))
runs this every Monday. If the stops changed, it runs the relay tests and opens
a pull request.

Stop data © Chicago Transit Authority, used under CTA's developer terms.
