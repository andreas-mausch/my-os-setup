{
  pkgs,
  gufo,
}:
let
  manifest = builtins.fromJSON (builtins.readFile ./models.lock.json);
  upstreamManifest = builtins.fromJSON (
    builtins.readFile (gufo + "/src/models/qwen38_flash_next/models.lock.json")
  );
  catalog = import ./catalog.nix;
  qwen4 = manifest.models.qwen4-35b-a3b;
  qwenImage = manifest.models."qwen-image-2.1";
  upstreamQwenImage = builtins.fromJSON (
    builtins.readFile (gufo + "/src/models/qwen_image_21/models.lock.json")
  );
  upstreamQwen4 = builtins.fromJSON (
    builtins.readFile (gufo + "/src/models/qwen4_35b_a3b/models.lock.json")
  );
  withoutReadmes = builtins.mapAttrs (
    _: component:
    component
    // {
      files = builtins.filter (file: file.path != "README.md") component.files;
    }
  );
  filesFor =
    directory: components:
    pkgs.lib.concatMap (
      component:
      map (file: {
        name = "${directory}/${file.destination or file.path}";
        path = pkgs.fetchurl {
          name = builtins.baseNameOf file.path;
          url =
            component.source.url
              or "https://huggingface.co/${component.source.hf}/resolve/${component.source.revision}/${file.path}";
          sha256 = file.sha256;
        };
      }) component.files
    ) (builtins.attrValues components);
in
assert
  (
    manifest
    // {
      models = builtins.mapAttrs (_: withoutReadmes) (
        builtins.removeAttrs manifest.models [
          "qwen4-35b-a3b"
          "qwen-image-2.1"
          "hyperflow-h3-flash"
          "lustify-krea2-v10-turbo"
        ]
      );
    }
  ) == (
    upstreamManifest
    // {
      models = builtins.removeAttrs upstreamManifest.models [ "flash-next-q4" ] // {
        "qwen3.8-flash-next" = builtins.removeAttrs upstreamManifest.models.flash-next-q4 [ "mtp" ];
      };
    }
  );
assert withoutReadmes qwen4 == builtins.removeAttrs upstreamQwen4.models.qwen4-35b-a3b-q4 [ "mtp" ];
assert
  qwenImage == {
    weights = upstreamQwenImage.models."qwen-image-2.1".weights // {
      files = builtins.filter (
        file: file.path != ".gitattributes"
      ) upstreamQwenImage.models."qwen-image-2.1".weights.files;
    };
  };
assert builtins.attrNames catalog == builtins.attrNames manifest.models;
pkgs.linkFarm "iso-ai-models" (
  pkgs.lib.concatMap (
    id:
    let
      entry = catalog.${id};
      components = manifest.models.${id};
      files = pkgs.lib.concatMap (component: component.files) (builtins.attrValues components);
      requiredFiles = builtins.listToAttrs (
        map (file: {
          name = file.destination or file.path;
          value = file.size;
        }) (builtins.filter (file: file.path != "README.md") files)
      );
    in
    filesFor entry.directory components
    ++ pkgs.lib.optional (entry ? descriptor) {
      name = "${entry.directory}/model.inference.yaml";
      path = (pkgs.formats.yaml { }).generate "model.inference.yaml" (
        { inherit id; } // entry.descriptor // { inherit requiredFiles; }
      );
    }
  ) (builtins.attrNames catalog)
)
