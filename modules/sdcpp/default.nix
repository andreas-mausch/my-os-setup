{ config, pkgs, ... }:
let
  directory = config.generative-ai.models.directory;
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
    serviceConfig = {
      DynamicUser = true;
      SupplementaryGroups = [ "render" ];
      ExecStart = "${pkgs.stable-diffusion-cpp-vulkan}/bin/sd-server --listen-ip 127.0.0.1 --listen-port ${port} --model-dir ${directory} --backend vulkan0 --params-backend disk";
    };
  };
}
