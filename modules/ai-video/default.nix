{ config, pkgs, ... }:
let
  catalog = import ../../build/ai-models/catalog.nix;
  models = [
    "hyperflow-h3-flash"
    "lustify-krea2-v10-turbo"
  ];
  directory = config.generative-ai.models.directory;
  port = "4001";
in
{
  generative-ai.peers.video = {
    proxy = "http://127.0.0.1:${port}/sdcpp/v1";
    inherit models;
  };
  systemd.services.hyperflow-h3-flash = {
    description = "Shared stable-diffusion.cpp image and video server";
    unitConfig.ConditionPathIsDirectory = map (id: "|${directory}/${catalog.${id}.directory}") models;
    serviceConfig = {
      DynamicUser = true;
      SupplementaryGroups = [ "render" ];
      ExecStart = "${pkgs.stable-diffusion-cpp-vulkan}/bin/sd-server --listen-ip 127.0.0.1 --listen-port ${port} --model-dir ${directory} --backend vulkan0 --params-backend disk";
    };
  };
}
