{
  # T3 Code の server を常駐させ、tailnet の phone (native app) から繋ぐ。
  # `t3 serve --tailscale-serve` が tailscale serve を設定し、
  # https://radiata.<tailnet>.ts.net で出す (operator 権限は tailscale.nix で付けてある)。
  # server は 127.0.0.1 でしか待たないので firewall は開けない。繋ぐ device は
  # `t3 pair --tailscale` の QR で pairing する。
  #
  # server は ~/.t3 を lock するので、desktop app は自分の server を立てず
  # (Local environment を off)、この server に pairing して使う。app が同じ home の
  # server を見つけると止めて取ってしまうため。
  flake.modules.nixos."hosts/radiata" = {
    home-manager.users.rkv12 =
      { config, lib, pkgs, ... }:
      {
        programs.t3code.server = {
          enable = true;
          extraArgs = [
            "--no-browser"
            "--tailscale-serve"
            # provider session の既定の作業 folder
            config.home.homeDirectory
          ];
        };

        systemd.user.services.t3code = {
          Unit.After = [ "network-online.target" ];
          Service = {
            # agent (claude / codex)、git、gh、tailscale を user と system の profile から使う。
            Environment = [
              "PATH=${config.home.profileDirectory}/bin:/run/wrappers/bin:/run/current-system/sw/bin"
            ];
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
  };
}
