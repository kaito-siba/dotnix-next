{
  # 無ログの完全ハングが起きた際に原因を特定・自動復旧できるようにする。
  # - kernel.sysrq: 1 にして Magic SysRq 全機能を有効化 (既定 16 は sync のみ)
  # - softlockup / hardlockup / hung_task を panic に昇格させ、efi_pstore へ
  #   カーネルのスタックトレースを残す
  # - kernel.panic: panic 後 10 秒で自動再起動し、リモート運用中でも復帰させる
  flake.modules.nixos.base = {
    boot.kernel.sysctl = {
      "kernel.sysrq" = 1;
      "kernel.softlockup_panic" = 1;
      "kernel.hardlockup_panic" = 1;
      "kernel.hung_task_panic" = 1;
      "kernel.panic" = 10;
    };
  };
}
