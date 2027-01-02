{
  pkgs,
  lib,
  variantName,
  withModels,
  offlineSource,
  modelFiles,
  modelsDirectory,
  modelCatalog,
  mapFiles,
  sshKeysFile,
  repositoryRemote,
  installerCli,
  offlineSystem,
}:
let
  withMaps = mapFiles != null;
  # Reuse NixOS' Calamares configuration and native view/storage modules.
  # Only replace the generic configuration generator with our flake adapter.
  yaml = name: value: pkgs.writeText name (builtins.toJSON value);
  calamaresConfig = {
    modules-search = [
      "local"
      "@out@/lib/calamares/modules"
    ];
    instances = [
      {
        module = "packagechooser";
        id = "ssh";
        config = "desktop-ssh.conf";
      }
      {
        module = "uefiwelcome";
        id = "uefiwelcome";
        config = "welcome.conf";
      }
      {
        module = "desktop";
        id = "validate";
        config = "desktop-validate.conf";
      }
      {
        module = "desktop";
        id = "install";
        config = "desktop-install.conf";
        weight = 50;
      }
    ]
    ++ lib.optionals withModels [
      {
        module = "packagechooser";
        id = "models";
        config = "desktop-models.conf";
      }
    ]
    ++ lib.optionals withMaps [
      {
        module = "packagechooser";
        id = "maps";
        config = "desktop-maps.conf";
      }
    ];
    sequence = [
      {
        show = [
          "uefiwelcome"
          "locale"
          "keyboard"
          "users"
          "partition"
        ]
        ++ lib.optional withModels "packagechooser@models"
        ++ lib.optional withMaps "packagechooser@maps"
        ++ [
          "packagechooser@ssh"
          "summary"
        ];
      }
      {
        exec = [
          "desktop@validate"
          "partition"
          "mount"
          "desktop@install"
          "umount"
        ];
      }
      { show = [ "finished" ]; }
    ];
    branding = "nixos";
    prompt-install = true;
    dont-chroot = false;
    oem-setup = false;
    disable-cancel = false;
    disable-cancel-during-exec = true;
    hide-back-and-next-during-exec = true;
    quit-at-end = false;
  };
  calamaresSettings = yaml "settings.conf" calamaresConfig;
  escapeHTML = lib.replaceStrings [ "&" "<" ">" "\"" ] [ "&amp;" "&lt;" "&gt;" "&quot;" ];
  keyLines = lib.filter (line: builtins.match "[[:space:]]*(#.*)?" line == null) (
    lib.splitString "\n" (builtins.readFile sshKeysFile)
  );
  keyPreview =
    unnamed: line:
    let
      parsed = builtins.match "[[:space:]]*((ssh-|ecdsa-|sk-)[^[:space:]]+)[[:space:]]+([A-Za-z0-9+/=]+)([[:space:]]+(.*))?" line;
    in
    if parsed == null then
      "${unnamed} · (key preview unavailable)"
    else
      let
        key = builtins.elemAt parsed 2;
        comment = builtins.elemAt parsed 4;
        name = if comment == null || comment == "" then unnamed else comment;
        length = builtins.stringLength key;
      in
      "${escapeHTML (builtins.elemAt parsed 0)} …${
        builtins.substring (lib.max 0 (length - 16)) 16 key
      } · ${escapeHTML name}";
  keyList =
    unnamed: empty:
    if keyLines == [ ] then
      "<br/><b>${empty}</b>"
    else
      "<br/><br/><b>Keys:</b><br/>" + lib.concatMapStringsSep "<br/>" (keyPreview unnamed) keyLines;
  sshSettings = yaml "desktop-ssh.conf" {
    mode = "optionalmultiple";
    method = "legacy";
    labels.step = "SSH Access";
    labels."step[de]" = "SSH-Zugang";
    items = [
      {
        id = "";
        name = "Without SSH server";
        "name[de]" = "Ohne SSH-Server";
        description = "Select SSH access in the installed OS, in the initramfs, both, or neither.";
        "description[de]" =
          "SSH-Zugang im installierten OS, im Initramfs, in beiden oder in keinem aktivieren.";
        screenshot = "";
      }
      {
        id = "ssh";
        name = "Active in the OS";
        "name[de]" = "Aktiv im OS";
        description =
          "Allow login as the installed user with the image's provisioned public keys. Password and root login are disabled. Opens TCP port 22."
          + keyList "Unnamed" "No public keys supplied: no initial key login is configured.";
        "description[de]" =
          "Anmeldung als angelegter Benutzer mit den öffentlichen Schlüsseln des Images. Kein Passwort- oder Root-Login. Öffnet TCP-Port 22."
          + keyList "Ohne Namen" "Keine öffentlichen Schlüssel angegeben: kein anfänglicher Schlüsselzugang eingerichtet.";
        screenshot = "";
      }
      {
        id = "initramfs";
        name = "Active in the initramfs";
        "name[de]" = "Aktiv im Initramfs";
        description =
          "Permit remote LUKS unlocking with the image's public keys on TCP port 2222. Requires root encryption. No arbitrary commands or forwarding. For Wi-Fi, connect to the desired WPA2/WPA3-Personal network in the live system before installation; the active connection is copied for early boot. Its credentials and a dedicated SSH host key are stored in the unencrypted UKI. Does not enable SSH in the OS."
          + keyList "Unnamed" "No public keys supplied: remote unlock cannot be configured.";
        "description[de]" =
          "LUKS mit den öffentlichen Schlüsseln des Images auf TCP-Port 2222 entsperren. Erfordert Root-Verschlüsselung. Keine beliebigen Befehle oder Weiterleitungen. Für WLAN: Vor der Installation im Live-System mit dem gewünschten WPA2-/WPA3-Personal-Netz verbinden; die aktive Verbindung wird für den frühen Boot übernommen. Seine Zugangsdaten und ein separater SSH-Hostschlüssel liegen im unverschlüsselten UKI. Aktiviert SSH nicht im OS."
          + keyList "Ohne Namen" "Keine öffentlichen Schlüssel angegeben: Remote-Unlock kann nicht eingerichtet werden.";
        screenshot = "";
      }
    ];
  };
  spice = import ../spice.nix {
    inherit pkgs;
    settings = calamaresConfig;
  };
  mapSizeGiB =
    let
      gib = 1073741824;
      tenths = builtins.div (mapFiles.unpackedBytes * 10 + builtins.div gib 2) gib;
      whole = builtins.div tenths 10;
      fraction = tenths - whole * 10;
    in
    separator: "${toString whole}${separator}${toString fraction}";
  mapSettings = yaml "desktop-maps.conf" {
    mode = "optionalmultiple";
    method = "legacy";
    labels.step = "Offline Maps";
    labels."step[de]" = "Offline-Karten";
    items = [
      {
        id = "copy";
        name = "Copy bundled maps";
        "name[de]" = "Mitgelieferte Karten kopieren";
        description = "Copy all bundled map and resource files, including Wikipedia and terrain data. Requires about ${mapSizeGiB "."} GiB of additional storage.";
        "description[de]" =
          "Alle mitgelieferten Karten- und Ressourcendateien einschließlich Wikipedia- und Geländedaten kopieren. Benötigt etwa ${mapSizeGiB ","} GiB zusätzlichen Speicherplatz.";
        screenshot = "";
      }
    ];
  };
  modelSettings = yaml "desktop-models.conf" {
    mode = "optionalmultiple";
    method = "legacy";
    labels.step = "Model Weights";
    labels."step[de]" = "Modellgewichte";
    items = [
      {
        id = "qwen3.8-flash-next";
        name = "Qwen3.8-Flash-Next (GGUF, UD-Q4_K_XL)";
        "name[de]" = "Qwen3.8-Flash-Next (GGUF, UD-Q4_K_XL)";
        description = "Copy the model, DFlash2 draft and BF16 projector offline. Requires about 105 GiB of additional storage.";
        "description[de]" =
          "Modell, DFlash2-Draft und BF16-Projektor offline kopieren. Benötigt etwa 105 GiB zusätzlichen Speicherplatz.";
        screenshot = "";
      }
      {
        id = "qwen4-35b-a3b";
        name = "Qwen4-35B-A3B (GGUF, UD-Q4_K_XL + DFlash2)";
        description = "Copy the model, DFlash2 draft and BF16 projector offline. Requires about 35 GiB of additional storage.";
        "description[de]" =
          "Modell, DFlash2-Draft und BF16-Projektor offline kopieren. Benötigt etwa 35 GiB zusätzlichen Speicherplatz.";
        screenshot = "";
      }
    ]
    ++ lib.optional (modelCatalog ? lustify-krea2-v10-turbo) {
      id = "lustify-krea2-v10-turbo";
      name = "Lustify v10 (Krea 2 Turbo, Q4_0 GGUF)";
      description = "Copy the image model, text encoder and VAE offline. Requires about 10.3 GiB of additional storage.";
      "description[de]" =
        "Bildmodell, Textencoder und VAE offline kopieren. Benötigt etwa 10,3 GiB zusätzlichen Speicherplatz.";
      screenshot = "";
    }
    ++ lib.optional (modelCatalog ? "qwen-image-2.1-turbo") {
      id = "qwen-image-2.1-turbo";
      name = "Qwen Image 2.1 Turbo (BF16, diffusers)";
      "name[de]" = "Qwen Image 2.1 Turbo (BF16, diffusers)";
      description = "Copy the image generation and editing model offline. Requires about 30 GiB of additional storage.";
      "description[de]" =
        "Modell für Bildgenerierung und Bildbearbeitung offline kopieren. Benötigt etwa 30 GiB zusätzlichen Speicherplatz.";
      screenshot = "";
    }
    ++ lib.optional (modelCatalog ? hyperflow-h3-flash) {
      id = "hyperflow-h3-flash";
      name = "HyperFlow H3 Flash (FL2VA + Ref2VA, Q4_K_M)";
      description = "Copy both video models and their shared encoder and VAEs offline. Requires about 40 GiB of additional storage.";
      "description[de]" =
        "Beide Videomodelle mit gemeinsamem Textencoder und VAEs offline kopieren. Benötigt etwa 40 GiB zusätzlichen Speicherplatz.";
      screenshot = "";
    }
    ++ lib.optional (modelCatalog ? faster-whisper-small) {
      id = "faster-whisper-small";
      name = "Faster Whisper Small (speech-to-text)";
      "name[de]" = "Faster Whisper Small (Spracherkennung)";
      description = "Copy the speech recognition model offline. Requires about 0.45 GiB of additional storage.";
      "description[de]" =
        "Spracherkennungsmodell offline kopieren. Benötigt etwa 0,45 GiB zusätzlichen Speicherplatz.";
      screenshot = "";
    }
    ++ lib.optional (modelCatalog ? "qwen3-tts-1.7b-base") {
      id = "qwen3-tts-1.7b-base";
      name = "Qwen3-TTS 1.7B Base (text-to-speech, Q8_0)";
      "name[de]" = "Qwen3-TTS 1.7B Base (Sprachausgabe, Q8_0)";
      description = "Copy the speech model offline. Clone voices from your own reference recordings; no voices are bundled. Requires about 2.5 GiB of additional storage.";
      "description[de]" =
        "Sprachmodell offline kopieren. Eigene Stimmen per Referenzaufnahme klonen; keine Stimmen enthalten. Benötigt etwa 2,5 GiB zusätzlichen Speicherplatz.";
      screenshot = "";
    };
  };
  partitionSettings = yaml "partition.conf" {
    efi = {
      mountPoint = "/boot";
      recommendedSize = "1GiB";
      minimumSize = "1GiB";
      label = "EFI";
    };
    userSwapChoices = [ "none" ];
    initialSwapChoice = "none";
    initialPartitioningChoice = "none";
    allowManualPartitioning = false;
    defaultPartitionTableType = "gpt";
    luksGeneration = "luks2";
    defaultFileSystemType = "btrfs";
    availableFileSystemTypes = [ "btrfs" ];
    requiredStorageGiB = if withModels then 256 else 32;
    showNotEncryptedBootMessage = true;
    enableLuksAutomatedPartitioning = true;
    preCheckEncryption = true;
    lvm.enable = false;
    partitionLayout = [
      {
        name = "root";
        filesystem = "btrfs";
        noEncrypt = false;
        mountPoint = "/";
        size = "100%";
      }
    ];
  };
  mountSettings = yaml "mount.conf" {
    extraMounts = [
      {
        device = "proc";
        fs = "proc";
        mountPoint = "/proc";
      }
      {
        device = "sys";
        fs = "sysfs";
        mountPoint = "/sys";
      }
      {
        device = "/dev";
        mountPoint = "/dev";
        options = [ "bind" ];
      }
      {
        device = "tmpfs";
        fs = "tmpfs";
        mountPoint = "/run";
      }
      {
        device = "/run/udev";
        mountPoint = "/run/udev";
        options = [ "bind" ];
      }
      {
        device = "efivarfs";
        fs = "efivarfs";
        mountPoint = "/sys/firmware/efi/efivars";
        efi = true;
      }
    ];
    # An empty list triggers Calamares' @/@home defaults. Explicitly mount
    # the top-level filesystem instead, with no additional subvolumes.
    btrfsSubvolumes = [
      {
        mountPoint = "/";
        subvolume = "";
      }
    ];
    mountOptions = [
      {
        filesystem = "efi";
        options = [
          "fmask=0077"
          "dmask=0077"
        ];
      }
      {
        filesystem = "btrfs";
        options = [
          "compress=zstd"
          "noatime"
        ];
      }
    ];
  };
  userSettings = yaml "users.conf" {
    defaultGroups = [
      "users"
      "networkmanager"
      "wheel"
    ];
    setRootPassword = false;
    doReusePassword = false;
    doAutologin = false;
    passwordRequirements = {
      minLength = 8;
      maxLength = 128;
    };
    allowWeakPasswords = false;
    user = {
      shell = "/run/current-system/sw/bin/fish";
      forbidden_names = [
        "root"
        "gufo"
        "nixos"
        "nobody"
        "daemon"
        "sshd"
      ];
    };
    hostname = {
      location = "EtcFile";
      writeHostsFile = false;
      forbidden_names = [ "localhost" ];
    };
  };
  installSettings = yaml "desktop-install.conf" {
    stage = "install";
    source = "${offlineSource}";
    target = variantName;
    storePathCount = toString (
      pkgs.runCommand "installer-store-path-count" { } ''
        wc -l < ${pkgs.closureInfo { rootPaths = [ offlineSystem ]; }}/store-paths > "$out"
      ''
    );
    inherit
      withMaps
      withModels
      repositoryRemote
      modelCatalog
      ;
  };
  validateSettings = yaml "desktop-validate.conf" {
    stage = "validate";
    inherit withMaps withModels modelCatalog;
  };
  welcomeModule = pkgs.stdenv.mkDerivation {
    pname = "calamares-uefi-welcome";
    version = "1";
    src = ./calamares/welcome;
    nativeBuildInputs = [
      pkgs.cmake
      pkgs.qt6.wrapQtAppsHook
    ];
    buildInputs = [ pkgs.calamares ] ++ pkgs.calamares.buildInputs;
    dontWrapQtApps = true;
    cmakeFlags = [
      "-DUPSTREAM_WELCOME=${pkgs.calamares}/lib/calamares/modules/welcome/libcalamares_viewmodule_welcome.so"
    ];
  };
  calamaresExtensions = pkgs.calamares-nixos-extensions.overrideAttrs (old: {
    postInstall = (old.postInstall or "") + ''
      mkdir -p $out/lib/calamares/modules/desktop
      cp -r ${welcomeModule}/lib/calamares/modules/uefiwelcome $out/lib/calamares/modules/
      cp ${./calamares/main.py} $out/lib/calamares/modules/desktop/main.py
      substituteInPlace $out/lib/calamares/modules/desktop/main.py \
        --replace-fail '@installerEnginePath@' '${installerCli}/lib/my-os-install' \
        --replace-fail '@installerCommand@' '${installerCli}/bin/my-os-install'
      mkdir -p $out/lib/calamares/modules/desktop/locale/de/LC_MESSAGES
      ${pkgs.gettext}/bin/msgfmt --check ${./calamares/locale/de.po} \
        -o $out/lib/calamares/modules/desktop/locale/de/LC_MESSAGES/desktop-installer.mo
      cp ${./calamares/module.desc} $out/lib/calamares/modules/desktop/module.desc
      cp ${calamaresSettings} $out/etc/calamares/settings.conf
      # Offline installation must not be blocked by upstream's Internet check.
      sed -i '/^[[:space:]]*- internet$/d' $out/etc/calamares/modules/welcome.conf
      substituteInPlace $out/etc/calamares/settings.conf --replace-fail @out@ $out
      ${spice.install}
      cp ${partitionSettings} $out/etc/calamares/modules/partition.conf
      cp ${userSettings} $out/etc/calamares/modules/users.conf
      cp ${sshSettings} $out/etc/calamares/modules/desktop-ssh.conf
      cp ${mountSettings} $out/etc/calamares/modules/mount.conf
      ${lib.optionalString withModels ''
        cp ${modelSettings} $out/etc/calamares/modules/desktop-models.conf
      ''}
      ${lib.optionalString withMaps ''
        cp ${mapSettings} $out/etc/calamares/modules/desktop-maps.conf
      ''}
      cp ${installSettings} $out/etc/calamares/modules/desktop-install.conf
      cp ${validateSettings} $out/etc/calamares/modules/desktop-validate.conf
    '';
  });
in
{
  inherit calamaresExtensions welcomeModule;
  offlinePackages = spice.offlinePackages;
}
