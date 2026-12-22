{
  # T3 Code の server (hm."t3code/server") を tailnet の phone (native app) から繋ぐ。
  # `t3 serve --tailscale-serve` が tailscale serve を設定し、
  # https://radiata.<tailnet>.ts.net で出す (operator 権限は tailscale.nix で付けてある)。
  # server は 127.0.0.1 でしか待たないので firewall は開けない。繋ぐ device は
  # `t3 pair --tailscale` の QR で pairing する。
  flake.modules.nixos."hosts/radiata" = {
    home-manager.users.rkv12.programs.t3code.server.extraArgs = [ "--tailscale-serve" ];
  };
}
