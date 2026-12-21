# relay

A Cloudflare Worker (free plan) that sits between the watch and CTA. It keeps
the CTA API keys off the watch and returns small JSON.

## Endpoints

| Endpoint                       | Returns |
|--------------------------------|---------|
| `GET /health`                  | `{"ok":true}` (no token needed) |
| `GET /nearby?lat=..&lon=..`    | Nearest 'L' stations (≤ 800 m, max 2) then bus stops (≤ 400 m, max 3) |
| `GET /arrivals?lat=..&lon=..`  | The same stops, each with up to 3 live arrivals |

If the `APP_TOKEN` secret is set, every endpoint except `/health` needs the
header `X-App-Token: <token>`. Otherwise it returns 401.

Example (`/arrivals` at Clark & Lake, trimmed):

```json
{"stops":[
  {"id":40380,"name":"Clark/Lake","dist":5,"type":"train",
   "arrivals":[{"route":"Blue","dest":"O'Hare","min":0},
               {"route":"Brown","dest":"Kimball","min":8}]},
  {"id":1864,"name":"Clark & Lake","dist":24,"type":"bus",
   "arrivals":[{"route":"146","dest":"Museum Campus","min":0,"dir":"S"},
               {"route":"24","dest":"79th Red Line","min":1,"dir":"S","dly":true}]},
  {"id":1885,"name":"Dearborn & Wacker/Lake","dist":136,"type":"bus",
   "arrivals":[],"note":"No service now"}]}
```

- `dist`: meters from you.
- `min`: minutes until arrival. 0 means due or approaching.
- `dir`: the bus direction's first letter (N/S/E/W).
- `dly`: CTA marks the vehicle as delayed.
- `sch`: the train time comes from the schedule, not live tracking.
- `note`: appears when a stop has no arrivals ("No arrivals", "No service now", "No departures listed", "Bus times unavailable", "Train times not set up").
- Trains ending their run at a station (a Red Line train to Howard, at Howard) are left out,
  since riders there can't board them. At a terminal where CTA lists only those, the note
  is "No departures listed".

Arrivals are cached for 25 seconds per stop, and failures for 5 seconds, so a
watch that keeps refreshing doesn't call CTA every time. A typical response is
under 1 KB.

## Limits and alerts

- **Rate limits** (`ratelimits` in `wrangler.jsonc`): 6 requests a minute per app
  install (the watch sends a random `X-Install-Id`) and 60 a minute per IP address,
  looser because phones on mobile networks often share one. Over the limit, the
  relay answers 429 and the watch says "Too many requests".
- **Usage alerts**: the Workers Free plan allows 100,000 requests a day per account.
  [`alerts/usage-alert.yml`](alerts/usage-alert.yml) is a GitHub Actions workflow
  that checks the count every two hours and opens an issue (which GitHub emails you
  about) at 50%, 80% and 95%. Run it from a separate private repository; the file
  explains the setup.

## Deploy your own

1. Get CTA API keys from the [CTA Developer Center](https://www.transitchicago.com/developers/):
   a **Bus Tracker** key and a **Train Tracker** key. They are separate applications.
   The relay works with only one of them. The missing type shows "times not set up".
2. Create a free [Cloudflare](https://dash.cloudflare.com/sign-up) account.
3. From this folder:

```bash
npm install
npx wrangler login
npx wrangler deploy                    # prints your https://cta-garmin-relay.<subdomain>.workers.dev URL
npx wrangler secret put CTA_BUS_KEY    # paste the key when asked; never as part of the command
npx wrangler secret put CTA_TRAIN_KEY
npx wrangler secret put APP_TOKEN      # any long random string; the watch app sends it
```

Setting a secret takes effect right away, with no redeploy needed.

## Develop

Needs Node 20+.

```bash
npm test                       # unit tests (no network)
cp .dev.vars.example .dev.vars # local secrets, gitignored
npm run dev                    # http://localhost:8787
curl -H "X-App-Token: change-me" "http://localhost:8787/nearby?lat=41.8857&lon=-87.6309"
```

To get live arrivals locally, add your CTA keys to `.dev.vars`.
