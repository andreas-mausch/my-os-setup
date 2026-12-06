# OBS Studio

Desktop profiles install OBS Studio through nixpkgs' native `programs.obs-studio`
module; no user configuration is managed. Screen capture works through the
existing PipeWire and XDG desktop portal setup in the Plasma 6 Wayland session.

OBS's virtual camera output requires the `v4l2loopback` kernel module and
remains disabled. Enable it locally with
`programs.obs-studio.enableVirtualCamera = true;` if virtual camera output is
needed. Additional plugins can be added through
`programs.obs-studio.plugins`.
