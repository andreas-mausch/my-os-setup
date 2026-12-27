{
  lib,
  stdenv,
  fetchurl,
  glibc,
  makeWrapper,
  patchelf,
  python3,
}:
let
  version = "0.59.1";
  release = fetchurl {
    url = "https://github.com/jaedync/crucible-strix-halo/releases/download/v${version}/crucible-v${version}-linux-x86_64-gfx1151.tar.gz";
    hash = "sha256-832QauWqBMC/ivVshUbfPV3bnp7mQgTXsEj3rsAU8YI=";
  };
  # Snapshot of tools/crucible_cli/runtime-pin.json from Crucible v0.59.1
  # (byte-identical to the v0.51.2 snapshot; same ROCm core wheel).
  rocmWheel = fetchurl {
    url = "https://stable.repo.amd.com/rocm/core/whl-next/rocm-sdk-core/rocm_sdk_core-10.2.0-py3-none-linux_x86_64.whl";
    hash = "sha256-AkWmlMdVGjF6eGZvL8UYyHtA2ftk4tdvHw76Fl5XlCg=";
  };
  runtimeLibPath = lib.makeLibraryPath [
    glibc
    stdenv.cc.cc.lib
  ];
in
stdenv.mkDerivation {
  pname = "crucible";
  inherit version;

  src = release;

  # The release archive has its files at the top level rather than inside a
  # single directory, so keep the default unpack step from looking for one.
  sourceRoot = ".";

  nativeBuildInputs = [
    makeWrapper
    patchelf
    python3
  ];

  # The release binaries are prebuilt; keep their ELF files and path setup
  # explicit instead of letting the default fixup strip them.
  dontStrip = true;
  dontPatchELF = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 crucible "$out/libexec/crucible"
    install -Dm644 manifest.json "$out/share/crucible/manifest.json"
    printf '%s\n' ${version} > "$out/share/crucible/VERSION"

    mkdir -p "$out/lib/crucible"
    for plugin in libcrucible_*.so; do
      install -Dm755 "$plugin" "$out/lib/crucible/$plugin"
    done

    python3 ${./extract-runtime.py} ${./runtime-pin.json} ${rocmWheel} \
      "$out/lib/crucible/rocm"

    makeWrapper "$out/libexec/crucible" "$out/bin/crucible" \
      --prefix LD_LIBRARY_PATH : "$out/lib/crucible/rocm/lib:$out/lib/crucible/rocm/lib/llvm/lib:$out/lib/crucible/rocm/lib/rocm_sysdeps/lib:${runtimeLibPath}" \
      --set CRUCIBLE_NO_UPDATE_CHECK 1 \
      --set-default CRUCIBLE_ROOT "$out/share/crucible"

    runHook postInstall
  '';

  postFixup = ''
    rocmLibPath="$out/lib/crucible/rocm/lib:$out/lib/crucible/rocm/lib/llvm/lib:$out/lib/crucible/rocm/lib/rocm_sysdeps/lib:${runtimeLibPath}"

    patchelf \
      --set-interpreter ${glibc}/lib/ld-linux-x86-64.so.2 \
      --set-rpath "$rocmLibPath" \
      "$out/libexec/crucible"

    for plugin in "$out"/lib/crucible/libcrucible_*.so; do
      patchelf --set-rpath "$rocmLibPath" "$plugin"
    done

    # The private ROCm libraries keep their $ORIGIN RPATHs for each other, but
    # need the NixOS C/C++ runtime paths for libc, libstdc++ and libgcc_s.
    while IFS= read -r library; do
      existing_rpath=$(patchelf --print-rpath "$library" 2>/dev/null || true)
      if [ -n "$existing_rpath" ]; then
        patchelf --set-rpath "$existing_rpath:${runtimeLibPath}" "$library"
      else
        patchelf --set-rpath "${runtimeLibPath}" "$library"
      fi
    done < <(find "$out/lib/crucible/rocm" -type f \( -name '*.so' -o -name '*.so.*' \))
  '';

  meta = {
    description = "Crucible inference engine for Qwen3.8 Flash Next on AMD Strix Halo";
    homepage = "https://github.com/jaedync/crucible-strix-halo";
    license = lib.licenses.asl20;
    platforms = [ "x86_64-linux" ];
    mainProgram = "crucible";
  };
}
