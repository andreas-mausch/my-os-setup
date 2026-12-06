# KDE Connect

Desktop-derived profiles ship the KDE Connect daemon with the Plasma tray
frontend for clipboard sync and file sharing with Android devices. The daemon
autostarts inside the graphical session; pairing happens in the Plasma UI.

The firewall opens TCP and UDP 1714-1716. The daemon searches for a free port
starting at 1714, though in practice it rests on 1716. The range is
deliberately smaller than the 1714-1764 block in KDE's documentation: if all
three ports were occupied, discovery would fail. This needs several
concurrent graphical sessions and has not occurred. Ports only answer while a
graphical session runs, unpaired connections are rejected by the certificate
handshake, and traffic is encrypted with the paired device certificate after
pairing completes.
