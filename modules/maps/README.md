# Maps

Desktop-derived profiles install GPXSee and ExifTool from this module. The
`offline/` submodule provides the Full profile's offline-maps integration and
installs OsmAndMapCreator independently of the optional MCP server.
Home Manager deploys the unchanged Manjaro GPX export template to
`~/.local/share/exiftool/gpx.fmt`. Existing conflicting files receive Home
Manager backups.

Export GPS positions from photos or videos:

```sh
exiftool -p ~/.local/share/exiftool/gpx.fmt -ee FILE > out.gpx
```

Input files must contain GPS latitude and longitude. Open the resulting
track in GPXSee (`gpxsee out.gpx`). No personal tracks are included.
