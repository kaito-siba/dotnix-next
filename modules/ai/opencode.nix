{
  # OpenCode CLI。T3 Code からも使う (modules/t3code)。
  #
  # codex などと揃えて llm-agents から取る。冷却期間は llm-agents の
  # commit 固定で担保している (flake.nix)。
  flake.modules.homeManager.ai =
    { inputs, pkgs, ... }:
    {
      home.packages = [
        inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.opencode
      ];
    };
}
