# cta-garmin

CTA bus and 'L' train arrivals on a Garmin Forerunner 970. Open the app and it
uses your GPS to show the nearest CTA bus stops and train stations with their
next arrivals.

> **Status:** milestone 3 of 6. The relay is deployed and returns live bus
> arrivals (`/arrivals`). Train times are coded but wait on a Train Tracker key.
> The watch app is still a hello-world screen.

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

Windows (PowerShell, from the repo root):

```powershell
.\scripts\genkey.ps1      # once: writes ~\.connectiq\developer_key.der (outside the repo)
.\scripts\run-sim.ps1     # build + open in the simulator
```

Mac/Linux:

```bash
chmod +x scripts/*.sh
scripts/genkey.sh
scripts/run-sim.sh
```

**Back up your developer key.** Connect IQ store updates must be signed with
the same key. It is never committed: `.gitignore` blocks `*.der` and `*.pem`.

Environment overrides: `CIQ_SDK`, `JAVA_HOME`, `CIQ_DEV_KEY`, `CIQ_DEVICE`.

## Forking

Before you publish your own copy, change the app `id` in `watch/manifest.xml`
to your own 32 hex characters. Later milestones add steps for your own CTA API
keys and relay.

## License

MIT. See [LICENSE](LICENSE). Not affiliated with the Chicago Transit Authority or Garmin.
