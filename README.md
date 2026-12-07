# Flyby: Roman Telescope

A macOS screensaver that slowly flies around the first images from NASA's Nancy Grace Roman Space Telescope, at native resolution (one image pixel per screen pixel), in the spirit of the Apple TV and macOS aerial screensavers.

- Pans and zooms slowly around each image, keeping clear of the empty, dataless edges of the mosaics.
- After a few minutes, dissolves to the next image.
- A small credit sits in a bottom corner, switching sides now and then.

The images (up to about 10 gigapixels) are streamed as Deep Zoom tiles from STScI, the same ones behind NASA's pan/zoom viewer at https://science.nasa.gov/mission/roman-space-telescope/first-images/.

## Running it

```sh
swift run Flyby        # the development window
scripts/test.sh        # the tests
```

Image credit: NASA, STScI, Caltech/IPAC.
