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
  upstreamQwen4 = builtins.fromJSON (
    builtins.readFile (gufo + "/src/models/qwen4_35b_a3b/models.lock.json")
  );
  qwenImage = manifest.models."qwen-image-2.1-turbo";
  upstreamQwenImage = builtins.fromJSON (
    builtins.readFile (gufo + "/src/models/qwen_image_21/models.lock.json")
  );
  withoutReadmes = builtins.mapAttrs (
    _: component:
    component
    // {
      files = builtins.filter (file: file.path != "README.md") component.files;
    }
  );
  snapshotDirectory =
    component:
    "models--${
      builtins.replaceStrings [ "/" ] [ "--" ] component.source.hf
    }/snapshots/${component.source.revision}";
  relativeFile =
    entry: component: file:
    pkgs.lib.optionalString (entry.huggingFaceCache or false) "${snapshotDirectory component}/"
    + (file.destination or file.path);
  filesFor =
    entry: components:
    pkgs.lib.concatMap (
      component:
      let
        cached = entry.huggingFaceCache or false;
        cacheDirectory = builtins.dirOf (builtins.dirOf (snapshotDirectory component));
      in
      map (file: {
        name = "${entry.directory}/${relativeFile entry component file}";
        path = pkgs.fetchurl {
          name = builtins.baseNameOf file.path;
          url =
            component.source.url
              or "https://huggingface.co/${component.source.hf}/resolve/${component.source.revision}/${file.path}";
          sha256 = file.sha256;
        };
      }) component.files
      ++ pkgs.lib.optional cached {
        name = "${entry.directory}/${cacheDirectory}/refs/main";
        path = pkgs.writeText "hf-main-ref" component.source.revision;
      }
    ) (builtins.attrValues components);
in
assert
  (
    manifest
    // {
      models = builtins.mapAttrs (_: withoutReadmes) (
        builtins.removeAttrs manifest.models [
          "qwen4-35b-a3b"
          "qwen-image-2.1-turbo"
          "hyperflow-h3-flash"
          "lustify-krea2-v10-turbo"
          "qwen3-tts-1.7b-base"
          "faster-whisper-small"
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
    weights = upstreamQwenImage.models."qwen-image-2.1-turbo".weights // {
      files = builtins.filter (
        file: file.path != ".gitattributes"
      ) upstreamQwenImage.models."qwen-image-2.1-turbo".weights.files;
    };
  };
assert builtins.attrNames catalog == builtins.attrNames manifest.models;
pkgs.linkFarm "iso-ai-models" (
  pkgs.lib.concatMap (
    id:
    let
      entry = catalog.${id};
      components = manifest.models.${id};
      requiredFiles = builtins.listToAttrs (
        pkgs.lib.concatMap (
          component:
          map
            (file: {
              name = relativeFile entry component file;
              value = file.size;
            })
            (
              builtins.filter (
                file: file.path != "README.md" || (entry.huggingFaceCache or false)
              ) component.files
            )
        ) (builtins.attrValues components)
      );
    in
    filesFor entry components
    ++ pkgs.lib.optional (entry ? descriptor) {
      name = "${entry.directory}/model.inference.yaml";
      path = (pkgs.formats.yaml { }).generate "model.inference.yaml" (
        { inherit id; } // entry.descriptor // { inherit requiredFiles; }
      );
    }
  ) (builtins.attrNames catalog)
)
