{ pkgs, vscodeExtensions }:
with pkgs.vscode-extensions;
[
  editorconfig.editorconfig
  dbaeumer.vscode-eslint
  eamodio.gitlens
  vue.volar
  stylelint.vscode-stylelint
  jebbs.plantuml
  # Versions and hashes follow the extension catalog's flake input.
  vscodeExtensions.jellydn.vscode-hurl-runner
  vscodeExtensions.patbenatar.advanced-new-file
]
