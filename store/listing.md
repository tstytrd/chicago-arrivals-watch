# Connect IQ Store listing

Copy these into the Connect IQ developer dashboard when uploading `bin/CtaArrivals.iq`
(built with `.\scripts\build.ps1 -Package`). Each upload needs a higher version.

## Title (max 50)

```
Chicago Arrivals (for CTA riders)
```

## Description (max 4000)

```
See the next CTA 'L' trains and buses near you, right on your wrist.

Open the app and it uses your watch's GPS to find the closest 'L' stations (within about half a mile) and bus stops (within about a quarter mile), then shows the next arrivals at each: route or line, direction, destination, and minutes away. Press UP/DOWN to move between stops and START to refresh. Long names scroll so you can read them in full.

Needs your phone connected through Garmin Connect, and a relay server that holds your own CTA API keys. Setup instructions and source code: https://github.com/tstytrd/chicago-arrivals-watch

Data provided by CTA. This app is neither made nor endorsed by the CTA (Chicago Transit Authority).
```

## What's New

```
Finds your location faster, with a countdown while it searches. Train lines are shown as badges in the official CTA line colors.
```

## Other fields

| Field | Value |
|---|---|
| Category | Closest to travel or navigation, otherwise Tools |
| Collects user data | Yes. Privacy policy: https://github.com/tstytrd/chicago-arrivals-watch/blob/main/PRIVACY.md |
| ANT+ profiles | No |
| Regional limits | No |
| Cover image | `store/cover.png` (500x500) |
| Device icons | No |
| Screen images | `store/screen-*.png` |
| Email | A public contact address (not a personal one) |
| Source code URL | https://github.com/tstytrd/chicago-arrivals-watch |
| App migration | Yes |
| Monetization | No |

## Branding rules (CTA Trademark Guidelines for Developers)

- No CTA logo or anything resembling it in the app, icon or images.
- "CTA" never as the first word of the app name.
- The description and the app itself must say it is neither made nor endorsed by the CTA.
- CTA's standard bus/train icons and the 'L' line colors are allowed.
