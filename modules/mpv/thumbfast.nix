{ pkgs }:
# Experimental OSC Preview API support from po5/thumbfast PR #173.
# Pin the PR head rather than following a mutable pull-request reference.
pkgs.mpvScripts.thumbfast.overrideAttrs (_: {
  version = "0-unstable-2026-04-29-preview-api";
  src = pkgs.fetchFromGitHub {
    owner = "N-R-K";
    repo = "thumbfast";
    rev = "edbc294010bb0d7b3fc5f929c70c6f9b44132654";
    hash = "sha256-AQ28Nm+6SEELbFOa0PpCWWapcwwJ3G8ttB99QlGgeCs=";
  };
})
