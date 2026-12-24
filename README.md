# Chicago Arrivals (for CTA riders)

A Garmin watch app for CTA bus and 'L' train arrivals. Open the app and it
uses your GPS to show the nearest CTA bus stops and train stations with their
next arrivals.

> **This app is neither made nor endorsed by the CTA** (Chicago Transit Authority).
> Data provided by CTA. See [PRIVACY.md](PRIVACY.md) for what data the app uses.

> **Status:** published in the [Connect IQ Store](https://apps.garmin.com/en-US/apps/6e44b6c8-a69c-46f3-aeec-7f4fe0e4abe7).
> Live bus and 'L' train arrivals work.
> Current version: 1.0.3 (live-updating times, pull down for a new location).

Supported watches: Forerunner 165, 255 (all sizes), 265/265S, 570 (42 and 47 mm),
965 and 970; fenix 7, fenix 8 (43 and 47 mm); Venu 3, Venu X1; vivoactive 5 and 6.

## Using the app

Open **Chicago Arrivals**. It gets a GPS fix, asks the relay (through your phone)
for nearby stops, and shows one stop per screen:

- **UP/DOWN** or swipe: next or previous stop ('L' stations first, then buses, nearest first)
- **START** or tap: refresh now (reuses a GPS fix up to 2 minutes old)
- **Pull down** on the first stop (swipe down, or UP): get a new GPS fix, for when you've
  moved. A spinning arrow replaces the page number at the top while it searches.
- **BACK**: exit

Each arrival shows the route (in its line color for trains), the bus direction,
the destination, and the minutes until arrival. *Due* means it's arriving now,
orange minutes mean CTA reports a delay, and gray minutes mean a train time
comes from the schedule rather than live tracking. The time at the bottom shows
when the list was fetched.

While the app is open, arrival times update on their own every 30 seconds and count down
in between. After 10 minutes without a button press or swipe, the updates pause (the
bottom line says *START to update*) and the times only count down. Leaving the app
with BACK closes it; on watches that keep apps open in the background, GPS and timers
pause there.

While it looks for your location, it counts down from 30 seconds, then says
"Still looking" for up to a minute more.

If something's wrong, the app says what: no GPS fix, phone not connected,
relay not set up, wrong app token, too many requests, relay error, or no CTA
stops nearby.

## How it works

```
watch (Connect IQ) --phone--> relay (Cloudflare Worker) --> CTA Bus Tracker + Train Tracker
```

| Folder     | What it is                                                         |
|------------|--------------------------------------------------------------------|
| `watch/`   | Connect IQ watch app (Monkey C). `watch/icons/` has the app icon in each size the watches use |
| `relay/`   | Cloudflare Worker (free plan) that holds the CTA keys and returns small JSON. See [relay/README.md](relay/README.md) |
| `data/`    | `stops.json` (CTA bus stops and 'L' stations) and the script that builds it from CTA's GTFS feed. See [data/README.md](data/README.md) |
| `scripts/` | Build and simulator scripts (PowerShell for Windows, bash for Mac/Linux) |
| `tools/`   | `GenKey.java` (developer signing key without openssl), `MakeIcon.java` (app icon and store cover) |
| `store/`   | Connect IQ Store listing text, cover image and screenshots. See [store/listing.md](store/listing.md) |

## Build the watch app

You need:
- The [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/), installed with the SDK Manager, with the devices listed in `watch/manifest.xml` downloaded (at least the **Forerunner 970**, the default; set `CIQ_DEVICE` to build or simulate another).
- Java 11 or newer. Android Studio's bundled `jbr` works, and the scripts find it on their own.

First, tell the build where your relay is. Copy `watch/local.env.example` to
`watch/local.env` (gitignored) and set `RELAY_URL`. The app token is read from
`relay/.dev.vars`, or you can set `APP_TOKEN` in `local.env`. These become the app's
default settings. Anyone can change them later in the Garmin Connect app
(**Device → Activities & Apps → Chicago Arrivals → Settings**).

`DEBUG_LAT`/`DEBUG_LON` in `local.env` give **debug builds** a fixed location
(Clark & Lake in the example), so the simulator doesn't need GPS.
Release builds (`-Release` / `--release`) always use real GPS.

Windows (PowerShell, from the repo root):

```powershell
.\scripts\genkey.ps1          # once: writes ~\.connectiq\developer_key.der (outside the repo)
.\scripts\run-sim.ps1         # build + open in the simulator
.\scripts\build.ps1 -Release  # build for a real watch
.\scripts\build.ps1 -Package  # Connect IQ Store package: bin\CtaArrivals.iq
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
4. Follow CTA's [developer trademark guidelines](https://www.transitchicago.com/developers/branding/):
   no CTA logos, don't start the app name with "CTA", and say the app is neither made
   nor endorsed by the CTA. [store/listing.md](store/listing.md) has the details.

## License

MIT. See [LICENSE](LICENSE) and [NOTICE](NOTICE). This app is neither made nor endorsed by the CTA
(Chicago Transit Authority), and is not affiliated with Garmin. "CTA" is a trademark
of the Chicago Transit Authority, used here only to describe what the app works with.
