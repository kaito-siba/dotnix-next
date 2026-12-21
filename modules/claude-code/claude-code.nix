{
  # 以前は sadjow/claude-code-nix の latest を追っていたが、出たての版を即座に
  # 取り込むので冷却期間の方針と合わない。llm-agents は commit 固定で冷却期間を
  # 担保している (flake.nix)。
  flake.modules.homeManager.claude-code =
    { inputs, pkgs, ... }:
    {
      programs.claude-code = {
        enable = true;
        package = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.claude-code;
      };
    };
}
