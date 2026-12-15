{
  config,
  lib,
  pkgs,
  ...
}:
let
  directory = config.generative-ai.models.directory;
  catalog = import ../../build/ai-models/catalog.nix;
  bundles = lib.filter (entry: (entry.descriptor.backend or null) == "sdcpp") (
    builtins.attrValues catalog
  );
  # sd-server only searches recognized category directories directly below each root.
  modelRoots = [ directory ] ++ map (entry: "${directory}/${entry.directory}") bundles;
  modelArgs = lib.concatMapStringsSep " " (root: "--model-dir ${root}") modelRoots;
  port = "4001";
in
{
  generative-ai.peers.sdcpp = {
    proxy = "http://127.0.0.1:${port}/sdcpp/v1";
    models = [ ];
  };
  systemd.services.stable-diffusion = {
    description = "Shared stable-diffusion.cpp image and video server";
    unitConfig.ConditionPathIsDirectory = directory;
    # sd-server spawns ffmpeg at runtime to mux WebM audio for the MiniMax H3
    # recipes. The nixpkgs package does not reference ffmpeg, so the service
    # must put it on PATH. Without it, jobs with an audio VAE fail with
    # "WebM audio encoding requires FFmpeg" after sampling.
    path = [ pkgs.ffmpeg ];
    serviceConfig = {
      DynamicUser = true;
      SupplementaryGroups = [ "render" ];
      # sd-server's DGL sandbox only allows file writes under --output-dir
      # (default: <working directory>/output). Without a writable WorkingDirectory
      # the default points at a nonexistent path and EVERY DGL file write is
      # denied ("file write denied for 'output/...'"). StateDirectory gives the
      # service a persistent writable cwd (/var/lib/stable-diffusion);
      # ExecStartPre creates the output dir as the (already chowned) service user.
      StateDirectory = "stable-diffusion";
      ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p /var/lib/stable-diffusion/output";
      ExecStart = "${pkgs.stable-diffusion-cpp-vulkan}/bin/sd-server --listen-ip 127.0.0.1 --listen-port ${port} ${modelArgs} --backend vulkan0 --weight-residency-ttl 180 --output-dir /var/lib/stable-diffusion/output";
    };
  };
}
