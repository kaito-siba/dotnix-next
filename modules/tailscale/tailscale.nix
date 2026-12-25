{
  # tailscaled from nixpkgs on both platforms. On darwin this replaces the
  # App Store app: the network extension it carries only matters for the GUI,
  # and the open-source daemon is what Tailscale SSH needs anyway. nixpkgs
  # tracks upstream releases on both platforms at the same pace, where the
  # App Store build waits for Apple review.
  #
  # nix-darwin's module only starts the daemon; the node flags are set once
  # by hand (they persist in /var/lib/tailscale):
  #   sudo tailscale up --ssh --operator=$USER --accept-routes --accept-dns=true
  flake.modules.darwin.tailscale = {
    services.tailscale.enable = true;
  };

  # ssh / accept-routes / accept-dns はホストごとに必要なものだけ有効にする。
  flake.modules.nixos.tailscale =
    { config, lib, ... }:
    let
      cfg = config.tailscale;
    in
    {
      options.tailscale = {
        operator = lib.mkOption {
          type = lib.types.str;
          description = "root なしで tailscale コマンド (set / serve など) を使えるユーザー";
        };
        ssh = lib.mkEnableOption "Tailscale SSH の受け付け";
        # LAN の外から使うホストでだけ有効にする。LAN 内でも LAN 宛ての通信がサブネットルーター経由になり、
        # ルーターが止まると LAN のどこにも届かなくなる。
        acceptRoutes = lib.mkEnableOption "サブネットルーターの経路の利用";
        acceptDns = lib.mkEnableOption "MagicDNS と split DNS の利用";
      };

      config.services.tailscale = {
        enable = true;
        openFirewall = true;
        useRoutingFeatures = "client";
        # 値は tailscaled に残り続けるので、無効にするときも false を明示して渡す。
        extraSetFlags = [
          "--operator=${cfg.operator}"
          "--ssh=${lib.boolToString cfg.ssh}"
          "--accept-routes=${lib.boolToString cfg.acceptRoutes}"
          "--accept-dns=${lib.boolToString cfg.acceptDns}"
        ];
      };
    };
}
