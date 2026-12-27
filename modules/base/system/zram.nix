{
  # Swap が 0 だと systemd-oomd が劣化モードになり、メモリ枯渇時に
  # OOM Killer が動く前にシステム全体がフリーズしやすいため、
  # 全 NixOS ホストで zram swap を有効にする (ディスクに書かないため SSD 負荷も増えない)。
  flake.modules.nixos.base = {
    zramSwap.enable = true;
  };
}
