# Scanning

This directory contains the scanner CLI and the NAPS2 application configuration.

## CLI

`scana4 [output.jpg]` scans A4 at 300 DPI and converts the result to JPEG.
The default output is `scan.jpg` in the current directory. An existing output
file is never overwritten; pass another path to choose a different destination.

The command reads `scanimage -L` and uses the first remaining scanner device.
It skips SANE video/camera backends and devices described as webcams, cameras,
or video devices. No scanner ID is stored in the configuration or the script.

The command is installed as a system package by `cli/default.nix`; it does not
require a Home Manager activation step.

## NAPS2

`naps2/` contains the NAPS2 profiles, save defaults, and bundled German and
English Tesseract data. The NixOS module is imported by `default.nix`.
