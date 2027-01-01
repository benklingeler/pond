<img src="brand/banner.png" width="100%" alt="">

# Pond

Pond puts a quiet pixel pond with ducks behind your desktop icons, as a wallpaper and a screen saver for the Mac. Its sun, moon and weather follow your town, and everything in it answers to a click.

**Status:** Active. Pond is new, works and gets new versions. The screen saver and the clicks have had little testing on other Macs so far.

![A whole day on the pond in 30 seconds: the sun rises behind the mountains, clouds and rain pass, the ducks eat, play and fall asleep under the moon](docs/media/day.gif)

One day in 30 seconds, drawn by the code of the app with sample weather. [Full video](docs/media/day.mp4).

- **The day is your day.** Sun and moon rise and set behind the mountains when they do in your town. The pond is light by day, warm at dawn and dusk, and nearly black at night.
- **The weather is outside weather.** Clouds, rain and snow come from the current weather in your town. Below 0 °C the pond freezes, and the ducks walk on the ice.
- **The ducks live there.** They swim, get hungry, ask for bread and sleep at night. Neglected ducks get grumpy, nothing worse.
- **What you need at a glance.** Time, weather, date, the start of your next meeting and the battery stand in the corner. Each can be hidden.
- **It saves the battery.** Without the charger, or in Low Power Mode, the pond stands still and changes once a minute. It does the same while windows cover the whole desktop.
- **The same pond as a screen saver**, with your ducks and your weather, but without the next meeting, because others may see it.

## Install

You need a Mac with Apple silicon, macOS 15 or later and the Xcode Command Line Tools.

```bash
brew install benklingeler/tap/pond
pond
```

Homebrew builds Pond on your Mac, and `pond` starts it. There is no app to download, because Pond is not signed with a paid Apple developer certificate and macOS would block it.

**Before you start it:** while Pond runs, it replaces your wallpaper with a still picture of the pond, because macOS tints the menu bar to match the wallpaper and shows it on the lock screen. **Quit Pond** in the duck menu puts your picture back on the spaces that are showing. On other spaces you have to set it again by hand. Pond remembers one picture per display, so if your spaces have different ones, you get the one it replaced last.

### Screen saver

```bash
pond saver
```

This copies the screen saver into `~/Library/Screen Savers`. Then choose Pond in System Settings under Screen Saver, Other.

### Upgrade

Quit Pond in the duck menu first. Then:

```bash
brew update && brew upgrade pond
pond
```

If you use the screen saver, run `pond saver` again too.

### Build it yourself

```bash
git clone https://github.com/benklingeler/pond.git
cd pond
scripts/install.sh
```

This builds the app and the screen saver, puts them into `~/Applications` and `~/Library/Screen Savers`, and starts the app.

### Remove it

Quit Pond in the duck menu first, so that your wallpaper comes back. Then:

```bash
brew uninstall pond
rm -r ~/Library/"Screen Savers"/Pond.saver
```

If you built it yourself, delete `~/Applications/Pond.app` instead of the first command.

These stay until you delete them:

- `~/Library/Preferences/com.benklingeler.pond.plist`: your settings, town and ducks, and where your earlier wallpapers are
- `~/Library/Application Support/Pond`: the still pictures
- `~/Library/Caches/com.benklingeler.pond` and `~/Library/HTTPStorages/com.benklingeler.pond`: what macOS keeps from the weather requests

## A day on the pond

![Six pictures of the pond: sunrise at 07:06, morning, afternoon, sunset at 18:54, evening with the rising moon and the night with sleeping ducks](docs/media/day.png)

![The pond in rain, and frozen in snow](docs/media/weather.png)

## The ducks

![Five pictures of the ducks: hungry with a piece of bread above them, fed, petted with hearts, at play with the ball, and asleep](docs/media/ducks.png)

A full duck gets hungry again in seven and a half hours, also while Pond is not running. At night, from 23:00 to 7:00, the ducks sleep most of the time.

## Use

Click on anything that no window covers. A selection box and a click on the info line leave the pond alone.

| Click on | What happens |
| --- | --- |
| A duck | It is petted |
| The open pond | A piece of bread falls |
| The ball | It flies, and the ducks swim after it |
| The frog or a lily pad | The frog hops or dives there |
| The reeds | They rustle. Dragonflies come out by day, fireflies at night |
| The deep water | Bubbles rise and the fish flee |
| The sun, the moon, a cloud | Rays, a shooting star, a shower |
| The open sky | A gust of wind |
| The snow on the ice, while the pond is frozen | A snowman starts, right of the info line. Two more clicks on it finish it, and the ducks come to look |
| The battery | Turns the battery saver on or off. A leaf shows that it is on |

Kicked toward the snowman from nearby, the ball knocks its head off. A click puts it back. The snowman melts when the pond thaws, and is gone when Pond restarts. To see the ice on a warm day, set the weather to **Snow** in the settings.

The pond also notices the pointer: reeds bend away, the water ripples, fish come closer, and what can be clicked stands out a little. While the battery saver is on, this rests, and a click wakes the pond for 20 seconds.

The duck in the menu bar feeds the ducks, kicks the ball, pauses the pond and opens the settings. Set your town there first: without it, Pond guesses the sun from your time zone and shows no weather.

### Settings

A small pond on top of the window shows every change at once. You choose the number of ducks, the time of day and the weather, either real or always the same, how strong the colors are, and what the info line shows. Under **More** are 12 or 24 hours, °C or °F, the size of the pixels, the displays that show the pond, the battery saver and the start at login.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/media/settings-dark.png">
  <img src="docs/media/settings-light.png" width="460" alt="The settings window: a small pond on top, then the town, ducks, ball, time of day, weather and colors, the parts of the info line, and more options below">
</picture>

## Privacy

Pond has no account and collects nothing. The name and the rounded position of your town go to [Open-Meteo](https://open-meteo.com) for the weather. Calendar and battery are read on your Mac and stay there. Pond asks for the calendar only to show when your next meeting starts, and you can refuse.

## Documentation

[CONTRIBUTING.md](CONTRIBUTING.md) explains how to build, test and draw the pictures. [BRAND.md](BRAND.md) holds the name, icon and colors, [RUNBOOK.md](RUNBOOK.md) the releases and known problems, and [CHANGELOG.md](CHANGELOG.md) what is new. Problems and ideas go into the [issues](https://github.com/benklingeler/pond/issues).

## License

Pond is under the [MIT License](LICENSE). Most icons in the info line are [Pixelarticons](https://github.com/halfmage/pixelarticons) by Gerrit Halfmann, also under the MIT License, see [LICENSE-ICONS.md](LICENSE-ICONS.md). Weather data by [Open-Meteo.com](https://open-meteo.com) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), free for non-commercial use.
