# relay

A Cloudflare Worker (free plan) that sits between the watch and CTA. It keeps
the CTA API keys off the watch and returns small JSON.

## Endpoints

| Endpoint                       | Status         | Returns |
|--------------------------------|----------------|---------|
| `GET /health`                  | done           | `{"ok":true}` (no token needed) |
| `GET /nearby?lat=..&lon=..`    | done           | Nearest 'L' stations (≤ 800 m, max 2) then bus stops (≤ 400 m, max 3) |
| `GET /arrivals?lat=..&lon=..`  | milestone 3    | The same stops, with up to 3 live arrivals each |

If the `APP_TOKEN` secret is set, every endpoint except `/health` needs the
header `X-App-Token: <token>`. Otherwise it returns 401.

Example (`/nearby` at Clark & Lake):

```json
{"stops":[
  {"id":40380,"name":"Clark/Lake","dist":5,"type":"train"},
  {"id":41660,"name":"Lake (Subway)","dist":274,"type":"train"},
  {"id":1864,"name":"Clark & Lake","dist":24,"type":"bus"},
  {"id":15904,"name":"LaSalle & Wacker/Lake","dist":135,"type":"bus"},
  {"id":1885,"name":"Dearborn & Wacker/Lake","dist":136,"type":"bus"}]}
```

`dist` is in meters.

## Develop

Needs Node 20+. From this folder:

```bash
npm install
npm test                       # unit tests (no network)
cp .dev.vars.example .dev.vars # local secrets, gitignored
npm run dev                    # http://localhost:8787
curl -H "X-App-Token: change-me" "http://localhost:8787/nearby?lat=41.8857&lon=-87.6309"
```

Deploying and the CTA keys come in milestone 3.
