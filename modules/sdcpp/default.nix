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
  # With DynamicUser, systemd places the state directory behind a symlink
  # (/var/lib/stable-diffusion -> /var/lib/private/stable-diffusion). The DGL
  # write policy resolves relative paths against the working directory and
  # compares them against the canonicalized output directory, so both must use
  # the real state path — symlinked paths fail the comparison.
  stateDir = "/var/lib/private/stable-diffusion";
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
      # DGL file writes: relative paths resolve against the server's working
      # directory and must land under --output-dir; the policy compares against
      # the canonicalized output dir. StateDirectory alone is NOT enough: it
      # places the state behind the /var/lib/private symlink and does not
      # change the cwd, so relative ("output/...") and symlinked absolute
      # writes were denied ("file write denied for 'output/...'"). Pin cwd and
      # output dir to the real state path; ExecStartPre creates the output dir
      # as the (already chowned) service user.
      StateDirectory = "stable-diffusion";
      WorkingDirectory = stateDir;
      ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p ${stateDir}/output";
      ExecStart = "${pkgs.stable-diffusion-cpp-vulkan}/bin/sd-server --listen-ip 127.0.0.1 --listen-port ${port} ${modelArgs} --backend vulkan0 --weight-residency-ttl 180 --output-dir ${stateDir}/output";
    };
  };
}
