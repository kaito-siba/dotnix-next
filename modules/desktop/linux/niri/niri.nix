{
  flake.modules.nixos.desktop =
    { lib, pkgs, ... }:
    {
      # niri 26.04 (nixpkgs 収録) で blur が入ったため、flake input からの
      # ソースビルドをやめ binary cache の効く nixpkgs 版を使う。
      programs.niri.enable = true;

      programs.uwsm = {
        enable = true;
        waylandCompositors = {
          niri = {
            prettyName = "Niri";
            comment = "Niri compositor managed by UWSM";
            binPath = "/run/current-system/sw/bin/niri-session";
          };
        };
      };

      # switch-to-configuration は変わった user unit も止めて上げ直す。uwsm の
      # unit は止まると wayland-session-shutdown.target で session ごと落とし、
      # 中で動く nh も道連れになるので、switch では触らせない (次の login で入る)。
      systemd.user.services =
        lib.genAttrs
          [
            "wayland-wm@"
            "wayland-wm-env@"
            "wayland-session-bindpid@"
            "wayland-session-waitenv"
            "wayland-wm-app-daemon"
          ]
          (_: {
            restartIfChanged = false;
            # 既定の path (coreutils 等) が PATH を上書きし、niri-session が ps や
            # bash を見つけられず落ちるので、session の PATH をそのまま使わせる。
            path = lib.mkForce [ ];
          });

      xdg.portal = {
        enable = true;
        extraPortals = with pkgs; [ xdg-desktop-portal-gnome ];
      };

      environment.systemPackages = with pkgs; [
        # https://yalter.github.io/niri/Xwayland.html#using-xwayland-satellite
        xwayland-satellite
      ];
    };
}
