# Flyby: Roman Telescope

A macOS screensaver that slowly flies around the first images from NASA's Nancy Grace Roman Space Telescope, at native resolution (one image pixel per screen pixel), in the spirit of the Apple TV and macOS aerial screensavers.

![The screensaver flying over the Carina Nebula Complex, with the image's title and credit in the bottom-left corner](docs/screenshot.jpg)

- Pans and zooms slowly around each image, keeping clear of the empty, dataless edges of the mosaics.
- After a few minutes, dissolves to the next image.
- A small credit sits in a bottom corner, switching sides now and then.

## The images

All six come from NASA's [Roman Space Telescope first images](https://science.nasa.gov/mission/roman-space-telescope/first-images/). The screensaver streams them, up to about 10 gigapixels each, as the same Deep Zoom tiles that page's pan-and-zoom viewer uses, served by the Space Telescope Science Institute (STScI). Nothing is bundled with it.

| Image | Credit |
| --- | --- |
| Milky Way Core | NASA, STScI, Caltech/IPAC |
| Orion Nebula | NASA, STScI, Caltech/IPAC |
| Carina Nebula Complex | NASA, STScI, Caltech/IPAC |
| Large Magellanic Cloud Core | NASA, STScI, Caltech/IPAC |
| Ghostly Galaxy Fornax A | NASA, STScI, Caltech/IPAC |
| Abell 3128 Galaxy Cluster | NASA, Caltech/IPAC, STScI |

The screensaver shows each image's title and credit while it's on screen. This project isn't affiliated with or endorsed by NASA or STScI.

## Building it

You need macOS 14 (Sonoma) or later and a Swift 6 toolchain. Apple's free **Command Line Tools** are enough; a full Xcode works too but isn't needed, and neither is an Apple Developer account.

### 1. Get the Command Line Tools

Check whether they're installed:

```sh
xcode-select -p      # prints a path, such as /Library/Developer/CommandLineTools, if installed
swift --version      # should say Swift version 6.0 or later
```

If `xcode-select -p` prints an error, install them:

```sh
xcode-select --install
```

A dialog asks to install the tools; click **Install** and wait for it to finish (a few minutes), then run `swift --version` again.

If `swift --version` shows a version older than 6, update the tools in System Settings → General → Software Update. If `xcode-select -p` points at an Xcode that's no longer there, `sudo xcode-select --reset` points it back at what is installed.

### 2. Get the code and build it

```sh
gh repo clone bdizzz/flyby-roman-telescope     # or: git clone https://github.com/bdizzz/flyby-roman-telescope.git
cd flyby-roman-telescope
swift build
scripts/test.sh
```

There are no dependencies to download. `scripts/test.sh` runs `swift test`, adding the paths the test framework needs when only the Command Line Tools are installed.

The images stream from STScI as they're shown, so the screensaver needs an internet connection; it keeps up to 2 GB of tiles on disk so replays don't download again, or all of them with **Keep downloaded images** on.

## Installing the screensaver

From the checkout:

```sh
scripts/build-saver.sh --install
```

That builds `Flyby Roman Telescope.saver`, copies it to `~/Library/Screen Savers`, and restarts the screensaver host so it picks up the new code. Then choose it in System Settings → Screen Saver. Its **Options** have:

- **Show clock**: the time, in the bottom corner opposite the credit.
- **Zoom while panning**: on, the zoom drifts as it flies; off, each image keeps one scale and only pans.
- **Keep downloaded images**: saves every tile it shows, so nothing downloads twice. Off (the default), it keeps only the most recent 2 GB of tiles in its cache. On, the saved images take about 1 GB per hour of screensaver on a 4K screen at first, growing more slowly as it revisits places, up to about 13 GB once it has covered every part of all six images (9 GB of that is the Milky Way core). Turning it off deletes them.

It's signed ad hoc, so it runs on the Mac that built it. Sharing it needs a Developer ID and notarisation.

## Running it in a window

For development, the same flight runs in an ordinary window:

```sh
swift run Flyby
```

In the window: **N** skips to the next image, **F** toggles full screen, **Esc** or **Q** quits. Options for trying things out:

| Option | Does |
| --- | --- |
| `--scene 180` | Seconds on each image (default 180) |
| `--dissolve 4` | Seconds for the dissolve between images |
| `--image 0` | Start on this image (0 Milky Way Core, 1 Orion, 2 Carina, 3 LMC, 4 Fornax A, 5 Abell 3128) |
| `--seed 7` | Replay the same flights (the seed is printed at start) |
| `--time-scale 6` | Run the clock faster |
| `--flight-speed 2` | Fly faster than the calm default |
| `--clock` | Show the clock (the screensaver's Show clock option) |
| `--no-zoom` | Keep one scale per image (Zoom while panning off) |
| `--keep-images` | Save tiles for good (Keep downloaded images), in `~/Library/Application Support/FlybyRomanTelescope/Images` |
| `--size 1600x900` | Window size in points |
| `--fullscreen` | Start full screen |
| `--debug` | Print position, zoom level and tile counts each second |
| `--snapshot out-%t.png --at 10,30` | Save the screen (with the credit) at those times, then quit |

## How it works

- **Tiles** stream from STScI as needed, centre of the screen first, plus where the camera will be in a few seconds. Coarser levels are drawn underneath, so the screen is never blank. Tiles are kept on disk (`~/Library/Caches/FlybyRomanTelescope`, up to 2 GB), so the second time round costs nothing. With **Keep downloaded images** on they go to Application Support instead, for good.
- **Native resolution**: the camera zooms between one image pixel per screen pixel and about 2.8, never past native.
- **Empty edges**: each image's ~2K overview is scanned for solid black canvas; the camera only goes where the whole screen is covered by data.
- **Flight**: a smooth spline through waypoints about a screen apart, mostly ahead, biased toward busy regions, at about a screen width every 100 seconds.
- **Credit**: a small title and credit in a bottom corner, moving to the other corner halfway through each image and at each dissolve.

Image credit: NASA, STScI, Caltech/IPAC.
