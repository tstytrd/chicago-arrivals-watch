# Privacy policy: Chicago Arrivals (for CTA riders)

*Last updated: December 21, 2026*

Chicago Arrivals is a Garmin watch app that shows nearby CTA bus and 'L'
arrivals. This page explains what data it uses.

## What the app sends

When you open the app or press START to refresh, the watch sends this to the
app's relay server (a Cloudflare Worker), through your phone's Garmin Connect app:

- **Your current location** (latitude and longitude from the watch's GPS)
- **The app token** from the app's settings, which keeps strangers from using the relay

Nothing else is sent: no name, no account, no device ID, and no activity or health data.

## What the relay does with it

- It uses your location only to find the CTA stops within walking distance.
- It asks CTA's Bus Tracker and Train Tracker for arrivals at those **stops**.
  Your location is **not** sent to CTA, only stop numbers.
- It sends the stops and arrival times back to your watch.
- It does **not** store your location. Request logging is turned off, and the
  only thing it keeps (for 25 seconds, in memory) is CTA arrival times per stop.

Cloudflare, which runs the relay, may process connection data (such as IP
addresses) to operate its network. See [Cloudflare's privacy policy](https://www.cloudflare.com/privacypolicy/).

## What the app stores on your watch

Only its two settings: the relay URL and the app token. Location and arrivals
are kept in memory while the app is open and discarded when you close it.

## Running your own copy

This app is open source ([source code](https://github.com/tstytrd/chicago-arrivals-watch)).
If you build it with your own relay, this policy describes the code as written,
but you are responsible for how your own relay is configured.

## Not affiliated with CTA

This app is neither made nor endorsed by the CTA (Chicago Transit Authority).
Data provided by CTA.

## Questions

Email jfuent2@proton.me, or open an issue at
https://github.com/tstytrd/chicago-arrivals-watch/issues.
