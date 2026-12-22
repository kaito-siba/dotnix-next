let
  port = 3773;
in
{
  # T3 Code の server (hm."t3code/server") を同じ LAN の phone (native app) から繋ぐ。
  # この host は tailnet に繋いでいないので LAN で出す。`--lan` で
  # 0.0.0.0 に bind し、private network 以外からの接続は server が切る。繋ぐ device は
  # `t3 pair` の QR (LAN の address が入る) で pairing する。
  flake.modules.nixos."hosts/albiflora" = {
    # port は空いていないと自動でずれるので、firewall と揃えて固定する
    home-manager.users.w963n.programs.t3code.server.extraArgs = [
      "--lan"
      "--port"
      (toString port)
    ];

    networking.firewall.interfaces.enp129s0.allowedTCPPorts = [ port ];
  };
}
