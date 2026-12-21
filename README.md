# cta-garmin

CTA bus and 'L' train arrivals on a Garmin Forerunner 970. Open the app and it
uses your GPS to show the nearest CTA bus stops and train stations with their
next arrivals.

> **Status:** milestone 4 of 6. The watch app shows live bus arrivals in the
> simulator. Train times are coded but wait on a Train Tracker key. Next: testing
> on a real watch.

## Using the app

Open **CTA Arrivals**. It gets a GPS fix, asks the relay (through your phone)
for nearby stops, and shows one stop per screen:

- **UP/DOWN** or swipe: next or previous stop ('L' stations first, then buses, nearest first)
- **START** or tap: refresh
- **BACK**: exit

Each arrival shows the route (in its line color for trains), the bus direction,
the destination, and the minutes until arrival. *Due* means it's arriving now,
orange minutes mean CTA reports a delay, and gray minutes mean a train time
comes from the schedule rather than live tracking. The time at the bottom shows
when the list was fetched.

If something's wrong, the app says what: no GPS fix, phone not connected,
relay not set up, wrong app token, relay error, or no CTA stops nearby.

## How it works

```
watch (Connect IQ) --phone--> relay (Cloudflare Worker) --> CTA Bus Tracker + Train Tracker
```

| Folder     | What it is                                                         |
|------------|--------------------------------------------------------------------|
| `watch/`   | Connect IQ watch app (Monkey C) for the Forerunner 970             |
| `relay/`   | Cloudflare Worker (free plan) that holds the CTA keys and returns small JSON. See [relay/README.md](relay/README.md) |
| `data/`    | `stops.json` (CTA bus stops and 'L' stations) and the script that builds it from CTA's GTFS feed. See [data/README.md](data/README.md) |
| `scripts/` | Build and simulator scripts (PowerShell for Windows, bash for Mac/Linux) |
| `tools/`   | `GenKey.java`: makes the developer signing key without openssl     |

## Build the watch app

You need:
- The [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/), installed with the SDK Manager, with the **Forerunner 970** device downloaded.
- Java 11 or newer. Android Studio's bundled `jbr` works, and the scripts find it on their own.

First, tell the build where your relay is. Copy `watch/local.env.example` to
`watch/local.env` (gitignored) and set `RELAY_URL`. The app token is read from
`relay/.dev.vars`, or you can set `APP_TOKEN` in `local.env`. These become the app's
default settings. Anyone can change them later in the Garmin Connect app
(**Device → Activities & Apps → CTA Arrivals → Settings**).

`DEBUG_LAT`/`DEBUG_LON` in `local.env` give **debug builds** a fixed location
(Clark & Lake in the example), so the simulator doesn't need GPS.
Release builds (`-Release` / `--release`) always use real GPS.

Windows (PowerShell, from the repo root):

```powershell
.\scripts\genkey.ps1          # once: writes ~\.connectiq\developer_key.der (outside the repo)
.\scripts\run-sim.ps1         # build + open in the simulator
.\scripts\build.ps1 -Release  # build for a real watch
```

Mac/Linux:

```bash
chmod +x scripts/*.sh
scripts/genkey.sh
scripts/run-sim.sh
```

**Back up your developer key.** Connect IQ store updates must be signed with
the same key. It is never committed: `.gitignore` blocks `*.der` and `*.pem`.

Environment overrides: `CIQ_SDK`, `JAVA_HOME`, `CIQ_DEV_KEY`, `CIQ_DEVICE`, and
`RELAY_URL`, `APP_TOKEN`, `DEBUG_LAT`, `DEBUG_LON` (these take priority over `local.env`).

The simulator keeps the app's settings between runs, like a real watch does. After
changing `RELAY_URL` or `APP_TOKEN`, use **File → Reset All App Data** in the simulator
to pick up the new defaults.

## Forking

1. Deploy your own relay with your own CTA keys. See [relay/README.md](relay/README.md).
2. Put your relay URL in `watch/local.env`, then build.
3. Before you publish your own copy, change the app `id` in `watch/manifest.xml`
   to your own 32 hex characters.

## License

MIT. See [LICENSE](LICENSE). Not affiliated with the Chicago Transit Authority or Garmin.
