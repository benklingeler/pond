# Pond

An animated pixel wallpaper for macOS: a dark pond with ducks, the time, the weather, the date, your next meeting and
the battery. It lies below the desktop icons.

- Click the pond to throw bread, click a duck to pet it. Hungry or neglected ducks get grumpy, nothing worse.
- The sun crosses the sky from sunrise to sunset in your town, the moon from sunset to sunrise.
- The duck in the menu bar has everything else: number of ducks, battery saver, town, start at login.
- The battery saver shows a still picture that changes once a minute. A click wakes the ducks for 20 seconds. By
  default it turns on when the Mac runs on battery. A click on the leaf in the wallpaper moves on from automatic to on
  to off, and the duck menu has the same three modes.
- While Pond runs, the system wallpaper is a plain dark picture, because macOS tints the menu bar to match it. Quit
  from the duck menu puts your picture back on the spaces that are showing. The others need it set by hand.
- Nothing is drawn while windows cover the whole desktop.

## Install

Needs macOS 15 and the Xcode command line tools.

```sh
scripts/install.sh
```

This builds the app, puts it into `~/Applications/Pond.app` and starts it.

## Privacy

The town goes to [Open-Meteo](https://open-meteo.com) for the weather (free for non-commercial use, data CC BY 4.0).
Calendar and battery are read on the Mac. Of a meeting only the start time is shown.

## Development

`Pond --snapshot out.png snow` draws the wallpaper with sample data into a picture, without a window. The other words
it knows are in `Sources/Pond/Snapshot.swift`.
