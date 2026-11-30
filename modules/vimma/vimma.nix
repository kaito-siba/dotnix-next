{
  # Vimma: Firefox ベースのキーボード操作のブラウザ。upstream に flake が無いので
  # release tarball を firefox-bin と同じ手順で patchelf し、wrapFirefox で包む。
  # darwin の release は Apple Silicon の dmg だけで、まだ入れていない。
  flake.modules.homeManager.vimma =
    { pkgs, ... }:
    let
      vimma-unwrapped = pkgs.callPackage ./_package.nix { };

      vimma = pkgs.wrapFirefox vimma-unwrapped {
        pname = "vimma";
        # wrapper 側でも自前の updater を止める。policies の DisableAppUpdate は
        # Mozilla の updater しか止めない。
        extraPrefs = ''
          lockPref("vimma.update.enabled", false);
        '';
      };
    in
    {
      home.packages = [ vimma ];
    };
}
