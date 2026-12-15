# Sliver

A minimal macOS menu bar monitor: four thin vertical bars for CPU, CPU temperature, GPU and RAM.

<img src="docs/menu-bar.png" width="380" alt="Sliver in the menu bar: CPU, CPU°, GPU and RAM bars, with CPU° red and RAM yellow">

<img src="docs/dropdown.png" width="290" alt="Sliver's dropdown: the same four bars with exact values">

The images are rendered by the app with sample values chosen to show the warning colours.

- Bars are white (or black on a light menu bar), yellow near the limit and red at it.
- Usage bars turn yellow at 75% and red at 90%.
- The temperature bar spans 30–100 °C, yellow from 80 °C and red from 95 °C.
- Clicking the item opens a dropdown with the same bars and exact values.

## Build

Requires macOS 13 or later on Apple Silicon and the Swift toolchain (Xcode or the Command Line Tools).

```bash
./build.sh run
```

This builds `build/Sliver.app` and launches it. Move the app to `/Applications` before enabling "Launch at login".

## Notes

CPU temperature is read through the private IOHIDEventSystem API, so the app can't be sandboxed and the reading may break on a future macOS release.

`Sliver --dump` prints one set of raw readings, and `Sliver --render <dir>` writes preview images of the menu bar item and dropdown (the ones above).
