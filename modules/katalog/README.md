# Katalog

Desktop profiles install Katalog 3.0 from a pinned upstream source, built
natively with Qt 6 and KDE Frameworks. `nix build .#katalog` builds the package
without building an ISO. Updating this custom package requires changing its
source revision and hash; it is not yet supplied by the locked Nixpkgs.

Collections and catalog databases remain writable, local application data.
Katalog can search previously cataloged files while their drives are offline.
Cataloging an NAS requires it to be reachable at scan time; this module neither
mounts an NAS nor initiates scans.

The requested `/mnt/nas` default has not been initialized yet. Upstream stores
devices and catalogs inside collections rather than a simple INI include list;
initialization awaits the choice between a catalog entry and a path suggestion.

Package build passed. Interactive UI and actual disconnected-NAS searching
have not been tested. No personal file index is committed.
