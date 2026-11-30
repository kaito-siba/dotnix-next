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

      # herdr (modules/shell/herdr/config.toml と modules/herdr-app/herdr-app.nix の
      # prefixed) に寄せた割り当て。Vimma の [keys] は action ごとに既定値を丸ごと
      # 置き換えるので、残したい既定のキーも書く。herdr と同じ意味の action が
      # Vimma に無いもの (last_pane, cycle_pane, open_notification_target,
      # reload_config, settings) は移せない。prefix+d (herdr の detach) は
      # Vimma では window を閉じる事になるので、既定の downloads_picker のまま。
      keys = {
        # IME は xremap が prefix で切る (modules/xremap/xremap.nix)。
        prefix = "ctrl+space";

        rename_tab = [ "prefix+," ];
        # herdrdev/herdr/discussions/1457
        close_pane = [ "prefix+ctrl+x" ];
        split_vertical = [
          "prefix+|"
          "prefix+\\"
        ];
        split_horizontal = [
          "prefix+minus"
          "prefix+_"
        ];
        rename_workspace = [
          "prefix+$"
          "prefix+shift+w"
        ];
        # herdr の goto (prefix+s)。Vimma の既定の prefix+g は herdr-app では
        # git まわりの mod なので外す。
        goto_picker = [
          "prefix+s"
          "ctrl+shift+a"
        ];

        # herdr-app の prefix 無しの割り当て。alt+left/right は Vimma では
        # 履歴の移動なのでそのまま。herdr-app の ctrl+1..9 (tab) は、Vimma の
        # normal mode の <C-6> (workspace.last) が ctrl+6 を覆い、[unbind] すると
        # [keys] の方も消えるので移さない。tab は prefix+数字と既定の alt+数字で
        # 選ぶ。
        focus_pane_left = [
          "prefix+h"
          "alt+h"
        ];
        focus_pane_down = [
          "prefix+j"
          "alt+j"
        ];
        focus_pane_up = [
          "prefix+k"
          "alt+k"
        ];
        focus_pane_right = [
          "prefix+l"
          "alt+l"
        ];
        swap_pane_left = [
          "prefix+shift+h"
          "alt+shift+h"
        ];
        swap_pane_down = [
          "prefix+shift+j"
          "alt+shift+j"
        ];
        swap_pane_up = [
          "prefix+shift+k"
          "alt+shift+k"
        ];
        swap_pane_right = [
          "prefix+shift+l"
          "alt+shift+l"
        ];
        next_tab = [
          "prefix+n"
          "alt+]"
          "ctrl+tab"
          "ctrl+pagedown"
        ];
        previous_tab = [
          "prefix+p"
          "alt+["
          "ctrl+shift+tab"
          "ctrl+pageup"
        ];
      };
    in
    {
      home.packages = [ vimma ];

      # store への link なので、Vimma の welcome や :mcp on は書き込めずにそう
      # 言うだけになる。設定はここで変える。
      xdg.configFile."vimma/config.toml".source = (pkgs.formats.toml { }).generate "vimma-config.toml" {
        inherit keys;
      };
    };
}
