# Flyby: Roman Telescope

A macOS screensaver that slowly flies around the first images from NASA's Nancy Grace Roman Space Telescope, at native resolution (one image pixel per screen pixel), in the spirit of the Apple TV and macOS aerial screensavers.

- Pans and zooms slowly around each image, keeping clear of the empty, dataless edges of the mosaics.
- After a few minutes, dissolves to the next image.
- A small credit sits in a bottom corner, switching sides now and then.

The images (up to about 10 gigapixels) are streamed as Deep Zoom tiles from STScI, the same ones behind NASA's pan/zoom viewer at https://science.nasa.gov/mission/roman-space-telescope/first-images/.

## Installing the screensaver

```sh
scripts/build-saver.sh --install
```

That builds `Flyby Roman Telescope.saver`, copies it to `~/Library/Screen Savers`, and restarts the screensaver host so it picks up the new code. Then choose it in System Settings → Screen Saver. Its **Options** have:

- **Show clock**: the time, in the bottom corner opposite the credit.
- **Zoom while panning**: on, the zoom drifts as it flies; off, each image keeps one scale and only pans.

It's signed ad hoc, so it runs on the Mac that built it. Sharing it needs a Developer ID and notarisation.

## Running it

```sh
swift run Flyby        # the development window
scripts/test.sh        # the tests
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
| `--size 1600x900` | Window size in points |
| `--fullscreen` | Start full screen |
| `--debug` | Print position, zoom level and tile counts each second |
| `--snapshot out-%t.png --at 10,30` | Save the screen (with the credit) at those times, then quit |

## How it works

- **Tiles** stream from STScI as needed, centre of the screen first, plus where the camera will be in a few seconds. Coarser levels are drawn underneath, so the screen is never blank. Tiles are kept on disk (`~/Library/Caches/FlybyRomanTelescope`, up to 2 GB), so the second time round costs nothing.
- **Native resolution**: the camera zooms between one image pixel per screen pixel and about 2.8, never past native.
- **Empty edges**: each image's ~2K overview is scanned for solid black canvas; the camera only goes where the whole screen is covered by data.
- **Flight**: a smooth spline through waypoints about a screen apart, mostly ahead, biased toward busy regions, at about a screen width every 100 seconds.
- **Credit**: a small title and credit in a bottom corner, moving to the other corner halfway through each image and at each dissolve.

Image credit: NASA, STScI, Caltech/IPAC.
