{ pkgs, ... }:
{
  imports = [ ../home-manager ];

  programs.fish.shellAliases.fd = "fd --ignore-case";
  home-manager.sharedModules = [ ./treemd-home.nix ];

  environment.systemPackages = with pkgs; [
    # 7-Zip ZS fork with Zstd, Brotli, LZ4, LZ5, Lizard and Fast-LZMA2 codecs;
    # provides 7z, 7za, 7zr and 7zz. Replaces the codec-restricted upstream _7zz.
    pkgs."_7zip-zstd"
    acpi
    # Includes aconnect and aseqdump for ALSA MIDI.
    alsa-utils
    ansifilter
    aha
    asciinema
    bandwhich
    barcode
    cadaver
    cmatrix
    curl
    colordiff
    dhex
    diceware
    dive
    dmidecode
    dnsutils
    doggo
    dos2unix
    dry
    duf
    ent
    enscript
    exiv2
    fd
    fdupes
    fatsort
    ffmpeg
    figlet
    # Provides gs for PostScript and PDF processing.
    ghostscript
    gpg-tui
    heimdall
    httpie
    httptap
    httrack
    hurl
    hwinfo
    # Provides icotool for ICO/CUR files.
    icoutils
    imagemagick
    img2pdf
    kopia
    lazydocker
    glibc.bin # The iconv executable; libiconv only provides headers on glibc.
    lshw
    lychee
    # CLI barcode generator; Nixpkgs names the non-GUI Zint package libzint.
    libzint
    lm_sensors
    mediainfo
    macchina
    miller
    msmtp
    multipath-tools
    ncdu
    net-tools
    # Provides the nghttp HTTP/2 client.
    nghttp2
    nmap
    # Provides ntpdate; time synchronization remains managed by timesyncd.
    ntp
    nvme-cli
    nvtop
    oath-toolkit
    oha
    openpgp-card-tools
    openssl
    optipng
    ouch
    paperkey
    par2cmdline
    parted
    pciutils
    pgpdump
    pngquant
    # Provides pdfimages and other PDF command-line utilities.
    poppler-utils
    procs
    ptcpdump
    # Provides pactl; does not enable the PulseAudio daemon.
    pulseaudio
    progress
    pv
    python3Packages.eyed3
    qpdf
    qrencode
    python3Packages.scapy
    # Maintained xsv fork; invoked as qsv, not an xsv compatibility alias.
    qsv
    # RabbitMQ management HTTP API client (rabbitmqadmin v2).
    rabbitmqadmin-ng
    ripgrep
    s-tui
    # Provides scanimage; scanner access is configured separately.
    sane-backends
    sequoia-sq
    smartmontools
    sshfs
    step-cli
    strace
    stress-ng
    svgo
    timg
    tokei
    tree
    treemd
    usql
    # Includes hwclock.
    util-linux
    # Includes both ascii2uni and uni2ascii.
    uni2ascii
    # Provides v4l2-ctl for video device inspection and control.
    v4l-utils
    visidata
    viu
    wget
    xan
    xh
    xxd
    yazi
    yq-go
    # Includes zbarimg for files and zbarcam for camera scanning.
    zbar
    zip
  ];
}
