{
  # T3 Code の server を user service で常駐させ、desktop app はそれに繋いで使う。
  # 別の device から届かせる方法 (tailnet、LAN) は host ごとに extraArgs へ足す。
  # 繋ぐ device は `t3 pair` の QR で pairing する。
  #
  # server は ~/.t3 を lock するので、desktop app は自分の server を立てず
  # (Local environment を off)、この server に pairing して使う。app が同じ home の
  # server を見つけると止めて取ってしまうため。
  flake.modules.homeManager."t3code/server" =
    { config, lib, pkgs, ... }:
    {
      programs.t3code.server = {
        enable = true;
        extraArgs = lib.mkMerge [
          [ "--no-browser" ]
          # provider session の既定の作業 folder。位置引数なので host の flag より後ろに置く
          (lib.mkAfter [ config.home.homeDirectory ])
        ];
      };

      systemd.user.services.t3code = {
        Unit.After = [ "network-online.target" ];
        Service = {
          # agent (claude / codex)、git、gh、tailscale を user と system の profile から使う。
          Environment = [
            "PATH=${config.home.profileDirectory}/bin:/run/wrappers/bin:/run/current-system/sw/bin"
          ];
          # 既定の on-failure だと正常終了したときに止まったままになる
          Restart = lib.mkForce "always";
          # 動いている turn を片付ける間を待つ
          TimeoutStopSec = 30;
        };
      };

      # desktop-settings.json は app も書く (window の位置など) ので、この値だけを混ぜる。
      home.activation.t3codeDesktopRemoteOnly = lib.hm.dag.entryAfter [ "linkGeneration" ] (
        lib.hm.generators.mkImpureConfigMerger {
          inherit pkgs;
          format = "json";
          empty = "{}";
          jqOperation = "$dynamic * $static";
          path = "${config.home.homeDirectory}/.t3/userdata/desktop-settings.json";
          staticSettings = (pkgs.formats.json { }).generate "t3code-desktop-settings" {
            localEnvironmentEnabled = false;
          };
        }
      );
    };
}
