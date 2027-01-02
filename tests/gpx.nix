{ pkgs, home-manager }:
pkgs.testers.runNixOSTest {
  name = "gpx-user-config";
  node.specialArgs.homeManager = home-manager;
  nodes.machine = {
    imports = [ ../modules/maps ];
    users.users.test.isNormalUser = true;
    home-manager.users.test = { };
    environment.systemPackages = [ pkgs.imagemagick ];
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("home-manager-test.service")
    machine.succeed("runuser -u test -- cmp /home/test/.local/share/exiftool/gpx.fmt ${../modules/maps/gpx.fmt}")
    machine.succeed("runuser -u test -- test ! -w /home/test/.local/share/exiftool/gpx.fmt")
    machine.succeed("exiftool -ver && test -x /run/current-system/sw/bin/gpxsee")
    machine.succeed("magick -size 1x1 xc:white /tmp/gps.jpg")
    machine.succeed("exiftool -overwrite_original -GPSLatitude=48.5 -GPSLatitudeRef=N -GPSLongitude=9.25 -GPSLongitudeRef=E -GPSAltitude=123 -GPSAltitudeRef=0 -GPSDateStamp=2026:01:02 -GPSTimeStamp=03:04:05 /tmp/gps.jpg")
    output = machine.succeed("runuser -u test -- exiftool -p /home/test/.local/share/exiftool/gpx.fmt -ee /tmp/gps.jpg")
    import xml.etree.ElementTree as ET
    root = ET.fromstring(output)
    ns = {"g": "http://www.topografix.com/GPX/1/0"}
    points = root.findall("g:trk/g:trkseg/g:trkpt", ns)
    assert len(points) == 1, output
    assert float(points[0].attrib["lat"]) == 48.5
    assert float(points[0].attrib["lon"]) == 9.25
    assert points[0].findtext("g:ele", namespaces=ns) == "123"
    assert points[0].findtext("g:time", namespaces=ns) == "2026-01-02T03:04:05Z"
  '';
}
