{
  pkgs,
  gufo,
  models,
}:
let
  manifest = builtins.fromJSON (builtins.readFile ./models.lock.json);
  upstreamManifest = builtins.fromJSON (
    builtins.readFile (gufo + "/src/models/qwen38_flash_next/models.lock.json")
  );
  qwen4 = manifest.models.qwen4-35b-a3b-q4;
  qwenImage = manifest.models."qwen-image-2.1";
  upstreamQwenImage = builtins.fromJSON (builtins.readFile (gufo + "/src/models/qwen_image_21/models.lock.json"));
  upstreamQwen4 = builtins.fromJSON (builtins.readFile (gufo + "/src/models/qwen4_35b_a3b/models.lock.json"));
  relative = pkgs.lib.removePrefix "${models.directory}/";
  withoutReadmes = builtins.mapAttrs (_: component: component // {
    files = builtins.filter (file: file.path != "README.md") component.files;
  });
  filesFor = directory: components: pkgs.lib.concatMap (
    component:
    map (file: {
      name = "${relative directory}/${file.destination or file.path}";
      path = pkgs.fetchurl {
        url = "https://huggingface.co/${component.source.hf}/resolve/${component.source.revision}/${file.path}";
        sha256 = file.sha256;
      };
    }) component.files
  ) (builtins.attrValues components);
in
assert (manifest // { models = builtins.mapAttrs (_: withoutReadmes) (builtins.removeAttrs manifest.models [ "qwen4-35b-a3b-q4" "qwen-image-2.1" "hyperflow-h3-flash" ]); }) == (upstreamManifest // {
  models = upstreamManifest.models // {
    flash-next-q4 = builtins.removeAttrs upstreamManifest.models.flash-next-q4 [ "mtp" ];
  };
});
assert withoutReadmes qwen4 == builtins.removeAttrs upstreamQwen4.models.qwen4-35b-a3b-q4 [ "mtp" ];
assert qwenImage == {
  weights = upstreamQwenImage.models."qwen-image-2.1".weights // {
    files = builtins.filter (file: file.path != ".gitattributes") upstreamQwenImage.models."qwen-image-2.1".weights.files;
  };
};
pkgs.linkFarm "qwen-models" (
  filesFor models.text-generation.qwen38FlashNext.directory manifest.models.flash-next-q4
  ++ filesFor models.text-generation.qwen4.directory qwen4
  ++ filesFor models.image-generation.qwenImage.directory qwenImage
  ++ filesFor models.video-generation.hyperflow.directory manifest.models.hyperflow-h3-flash
)
