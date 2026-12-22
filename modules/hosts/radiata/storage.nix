{ lib, ... }:
{
  flake.modules.nixos."hosts/radiata" = {
    fileSystems."/data" = {
      device = "/dev/disk/by-label/radiata-data";
      fsType = "ext4";
      options = [
        "nofail"
        "noatime"
      ];
    };

    # / は QLC の SATA SSD なので、NAS への大きな書き戻しで詰まらせない
    nas.cacheDir = "/data/cache/rclone";

    # auto-optimise-store が追加時に dedup 済みで、毎晩の全走査は読むだけになる
    nix.optimise.automatic = lib.mkForce false;

    systemd.tmpfiles.rules = [
      "d /data 0755 rkv12 users -"
    ];
  };
}
