# Pond

An animated pixel wallpaper and screen saver for macOS: a quiet pond with ducks, the time, the weather, the date, your
next meeting and the battery. The wallpaper lies below the desktop icons.

- The day follows the real sun in your town: light bluish gray by day, warm at dawn and dusk, nearly black with stars
  and a moon at night. Sun and moon rise and set behind the mountains. Clouds, rain and snow come from the current
  weather.
- Everything answers to a click. A selection box and a click on the info line leave the pond alone.

  | Click on | What happens |
  | --- | --- |
  | A duck | It is petted. Hungry or neglected ducks get grumpy, nothing worse. |
  | The open pond | A piece of bread falls. |
  | The ball | It flies, and the ducks swim after it. |
  | The frog or a lily pad | The frog hops or dives there. |
  | The reeds | They rustle. Dragonflies come out by day, fireflies at night. |
  | The deep water | Bubbles rise and the fish flee. |
  | The sun, the moon, a cloud | Rays, a shooting star, a shower. |
  | The open sky | A gust of wind. |

- The pond also answers to the pointer: reeds bend away, the water ripples, fish come closer, ducks and the ball bob, and
  what else can be clicked stands out a little. This rests while the battery saver is on.

- The battery saver shows a still picture that changes once a minute. A click on the battery turns it on and off, and the
  battery shows a leaf while it is on. A click on the pond wakes it for 20 seconds. By default the saver follows the
  charger.
- The duck in the menu bar feeds the ducks, kicks the ball and opens the settings.
- While Pond runs, the system wallpaper is a plain picture, light or dark like the pond, because macOS tints the menu bar to match it. Quit
  from the duck menu puts your picture back on the spaces that are showing. The others need it set by hand.
- Nothing is drawn while windows cover the whole desktop.

## Install

Needs macOS 15 and the Xcode command line tools.

```sh
scripts/install.sh
```

This builds the app and the screen saver, puts them into `~/Applications/Pond.app` and `~/Library/Screen Savers`, and
starts the app. Choose the screen saver in System Settings under Screen Saver, Other. It uses the settings, ducks and
weather of the app and leaves the next meeting out, because others may see it.

## Privacy

The town goes to [Open-Meteo](https://open-meteo.com) for the weather (free for non-commercial use, data CC BY 4.0).
Calendar and battery are read on the Mac. Of a meeting only the start time is shown.

## Development

`Pond --snapshot out.png snow` draws the wallpaper with sample data into a picture, without a window. The other words
it knows are in `Sources/Pond/Snapshot.swift`. The app and the screen saver share `Sources/Pond/Shared`.
