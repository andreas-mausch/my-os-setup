{ pkgs }:
let
  crucible = pkgs.callPackage ../modules/generative-ai/crucible/package.nix { };
in
pkgs.runCommand "crucible-package-tests" { } ''
  test -x ${crucible}/bin/crucible
  test -x ${crucible}/libexec/crucible
  test -f ${crucible}/lib/crucible/libcrucible_flashnext.so
  test -f ${crucible}/lib/crucible/rocm/lib/libamdhip64.so.7
  test -f ${crucible}/lib/crucible/rocm/lib/llvm/lib/libLLVM.so.24.0git
  test -f ${crucible}/lib/crucible/rocm/lib/rocm_sysdeps/share/libdrm/amdgpu.ids
  test -f ${crucible}/lib/crucible/rocm/licenses/rocr-LICENSE.md
  test -f ${crucible}/share/crucible/manifest.json
  ${crucible}/bin/crucible --version | grep -Fx 'crucible 0.51.2'
  touch "$out"
''
