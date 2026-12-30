# Brand

Pond looks like its pond at night: dark, quiet and drawn in pixels, with one duck awake.

## Name

**Pond**, with a capital P, in every language. In pictures it is written POND in the shapes of the clock. The command and the repository are `pond`.

## Icon

A mallard in front of the moon, 32 pixels wide, on a flat tile of Night. The duck is the one that swims in the app, taken from the same sprite.

- Flat: no gradients, glow, shadow or rim. macOS draws the edge of the tile.
- The beak is the only warm color.
- Icons up to 64 pixels show the duck alone on 18 pixels, not a scaled copy.
- The menu bar shows the same duck in one color.

## Pictures

| File | For |
| --- | --- |
| `brand/AppIcon.icns` | The app |
| `brand/icon.png` | Everywhere else, 1024 pixels wide |
| `brand/banner.png` | The top of the README |
| `brand/social.png` | Links to the repository. GitHub takes it only by hand, under Settings, General, Social preview |

`scripts/media.sh` draws all of them from the code of the app, with `demo/Brand.swift`. Never edit them by hand.

## Colors

| Name | Hex | For |
| --- | --- | --- |
| Night | `#101011` | Backgrounds, the icon tile |
| Moonlight | `#C9C9CC` | The name and text on Night |
| Moon | `#5B5C64` | The moon in the icon |
| Water | `#1B252E` | The pond at night |
| Crest | `#4A5966` | The edge of the water |
| Mallard | `#4F7A5F` | The head of the duck |
| Beak | `#D8A24A` | The one accent |
| Day | `#C6D0D8` | The sky by day |

`Sources/Pond/Shared/Tones.swift` holds all colors of the pond and how they change with the light.

## Type

In the pond and in pictures only the two pixel fonts of `Sources/Pond/Shared/Canvas.swift`, in capitals. Windows use the system font of the Mac.

## Layout

- One pixel grid for a whole picture. Ducks, letters and icons are never scaled against each other, turned or smoothed.
- Enlarge pictures only by whole numbers and without smoothing.
- The upper half stays empty except for the sky. The name stands on the left, where the clock is in the app.

## Words

Quiet, plain and short. Say what happens: "A piece of bread falls." No duck puns.
