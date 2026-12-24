# Connect IQ Store listing

Copy these into the Connect IQ developer dashboard when uploading `bin/CtaArrivals.iq`
(built with `.\scripts\build.ps1 -Package`). Each upload needs a higher version.

The public app and the private beta are separate store apps with separate app IDs:
the public one is in `watch/manifest.xml`; the beta used `3a048e7225b344e8b08ea1ea52d12ef2`. To upload
another beta build, put the beta ID back in the manifest for that build.

## Title (max 50)

```
Chicago Arrivals (for CTA riders)
```

## Description (max 4000)

Written for the public release, which should wait until train times work on the relay
(the Train Tracker key is set). Until then, keep the app in beta.

```
Live CTA bus and 'L' train arrivals for wherever you're standing in Chicago, right on your wrist. No setup, no account.

HOW IT WORKS
Open the app. It finds your location with your watch's GPS, then shows the closest 'L' stations (within about half a mile) and bus stops (within about a quarter mile), nearest first. For each one you see the next arrivals: the bus route and direction or the train line, where it's headed, and how many minutes away.

- UP/DOWN (or swipe) to move between stops
- Times update every 30 seconds while the app is open, and count down in between
- START (or tap) to refresh right away
- Moved? Pull down on the first stop (or press UP) to get your new location
- Train lines are shown in their official colors
- Delayed trains are shown in orange, and times based on the schedule rather than live tracking in gray
- Long stop names and destinations scroll so you can read them in full
- Distances follow your watch's unit setting

TIPS
The first location fix works best outdoors with a clear view of the sky. If you recorded an activity in the last few minutes, the app uses that location right away.

REQUIREMENTS
Your phone must be nearby with the Garmin Connect app running, since arrival times come over its internet connection.

PRIVACY
Your location is used only to find nearby stops and is never stored. Details: https://github.com/tstytrd/chicago-arrivals-watch/blob/main/PRIVACY.md

Free and open source: https://github.com/tstytrd/chicago-arrivals-watch
Questions or problems: jfuent2@proton.me

Data provided by CTA. This app is neither made nor endorsed by the CTA (Chicago Transit Authority), and is not affiliated with Garmin.
```

## What's New

For 1.0.3:

```
Arrival times now update every 30 seconds while the app is open and count down in between. Moved since you opened the app? Pull down on the first stop (or press UP) to get your new location. Also fixes a crash when pulling down.
```

Version history: 1.0.0 first public release; 1.0.1 live-updating times and pull-down for a new location; 1.0.2 was skipped in the store; 1.0.3 fixes the pull-down crash (Too Many Timers) on the Forerunner 970 and other watches.

## Other fields

| Field | Value |
|---|---|
| Category | Closest to travel or navigation, otherwise Tools |
| Collects user data | Yes. Privacy policy: https://github.com/tstytrd/chicago-arrivals-watch/blob/main/PRIVACY.md |
| ANT+ profiles | No |
| Regional limits | No |
| Cover image | `store/cover.png` (500x500) |
| Hero image | `store/hero.png` (1440x720), made with `java tools/MakeHero.java store/screen-1.png store/screen-3.png store/hero.png` |
| Device icons | No |
| Screen images | `store/screen-1.png` to `screen-5.png`, in that order (454x454) |
| Email | jfuent2@proton.me |
| Source code URL | https://github.com/tstytrd/chicago-arrivals-watch |
| App migration | Yes |
| Monetization | No |

## Branding rules (CTA Trademark Guidelines for Developers)

- No CTA logo or anything resembling it in the app, icon or images.
- "CTA" never as the first word of the app name.
- The description and the app itself must say it is neither made nor endorsed by the CTA.
- CTA's standard bus/train icons and the 'L' line colors are allowed.
