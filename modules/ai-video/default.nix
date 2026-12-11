{ config, pkgs, ... }:
let
  bundle = (import ../../build/ai-models/catalog.nix).hyperflow-h3-flash;
  directory = "${config.generative-ai.models.directory}/${bundle.directory}";
  port = "4001";
in
{
  generative-ai.peers.video = {
    proxy = "http://127.0.0.1:${port}/sdcpp/v1";
    models = [ "hyperflow-h3-flash" ];
  };
  systemd.services.hyperflow-h3-flash = {
    description = "HyperFlow H3 Flash video server";
    unitConfig.ConditionPathIsDirectory = directory;
    serviceConfig = {
      DynamicUser = true;
      SupplementaryGroups = [ "render" ];
      ExecStart = "${pkgs.stable-diffusion-cpp-vulkan}/bin/sd-server --listen-ip 127.0.0.1 --listen-port ${port} --model-dir ${directory} --params-backend disk";
    };
  };
}
