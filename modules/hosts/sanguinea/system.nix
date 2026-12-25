{
  flake.modules.nixos."hosts/sanguinea" = {
    nas.uid = 1001; # w963n

    # tag:agent のホスト。tailnet の policy で Tailscale SSH もサブネットルートも許可されていない
    tailscale = {
      operator = "w963n";
      acceptDns = true;
    };

    programs.nh.flake = "/home/w963n/repos/github.com/kaito-siba/dotnix-next";

    # Auto-login target for the tuigreet session configured in modules/desktop.
    services.greetd.settings.initial_session.user = "w963n";
  };
}
