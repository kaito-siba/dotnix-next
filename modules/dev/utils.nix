{
  # Language-agnostic development utilities.
  flake.modules.homeManager.dev =
    {
      pkgs,
      pkgs-unstable,
      ...
    }:
    {
      home.packages =
        (with pkgs; [
          git-filter-repo # history rewriting for repo surgery
          mise # some team projects use it as their task runner
        ])
        ++ [
          # stable ships 0.3 against upstream's 0.7.
          # 0.7 depends on onig_sys, but nixpkgs doesn't give it oniguruma.
          # Its libgit2-sys 0.17 wants libgit2 < 1.9, so let it fall back to the
          # vendored one (cargo's setup hook forbids that in preConfigure).
          (pkgs-unstable.keifu.overrideAttrs (old: {
            buildInputs = old.buildInputs ++ [ pkgs-unstable.oniguruma ];
            preBuild = (old.preBuild or "") + ''
              export LIBGIT2_NO_VENDOR=0
            '';
          })) # git commit graph TUI
        ];
    };
}
