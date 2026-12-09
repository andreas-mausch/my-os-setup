{
  inputs = {
    rust = {
      url = "file+https://go.zealdocs.org/d/com.kapeli/Rust/latest";
      flake = false;
    };
    python = {
      url = "file+https://go.zealdocs.org/d/com.kapeli/Python_3/latest";
      flake = false;
    };
  };

  outputs = inputs: {
    homeManagerModules.default = import ./docsets.nix (builtins.removeAttrs inputs [ "self" ]);
  };
}
