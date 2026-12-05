{ pkgs }:
with pkgs.vscode-extensions;
[
  editorconfig.editorconfig
  dbaeumer.vscode-eslint
  eamodio.gitlens
  vue.volar
  stylelint.vscode-stylelint
  jebbs.plantuml
  (pkgs.vscode-utils.buildVscodeExtension {
    pname = "advanced-new-file";
    version = "1.2.2";
    vscodeExtPublisher = "patbenatar";
    vscodeExtName = "advanced-new-file";
    vscodeExtUniqueId = "patbenatar.advanced-new-file";
    src = pkgs.fetchurl {
      url = "https://open-vsx.org/api/patbenatar/advanced-new-file/1.2.2/file/patbenatar.advanced-new-file-1.2.2.vsix";
      hash = "sha256-XkV1SVZWUsJKBwV3SGezy7wfLXL5Yu/fgm5EgXSi2jk=";
    };
    meta.license = pkgs.lib.licenses.mit;
  })
]
