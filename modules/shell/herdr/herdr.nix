{
  flake.modules.homeManager.shell =
    { pkgs, inputs, ... }:
    {
      # llm-agents の commit 固定で冷却期間を担保している (flake.nix)。
      home.packages = [ inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.herdr ];

      xdg.configFile."herdr/config.toml".source = ./config.toml;
    };
}
