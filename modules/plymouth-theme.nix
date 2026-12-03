{ pkgs }:
(pkgs.adi1090x-plymouth-themes.override { selected_themes = [ "abstract_ring" ]; }).overrideAttrs
  (old: {
    postInstall = (old.postInstall or "") + ''
      # Preserve the original animation size at 1080p, scaling each frame
      # proportionally for the display mode Plymouth actually uses.
      substituteInPlace "$out/share/plymouth/themes/abstract_ring/abstract_ring.script" \
        --replace-fail 'flyingman_image[i] = Image("progress-" + i + ".png");' \
        ' {
          frame = Image("progress-" + i + ".png");
          scale = Window.GetHeight(0) / 1080;
          flyingman_image[i] = frame.Scale(Math.Int(frame.GetWidth() * scale), Math.Int(frame.GetHeight() * scale));
        }'
      cat ${./plymouth-boot-selection.script} >> "$out/share/plymouth/themes/abstract_ring/abstract_ring.script"
    '';
  })
