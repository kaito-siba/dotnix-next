{
  # GUI front end for coding agents (Claude Code / Codex). nixpkgs の t3code は
  # 追従が遅いので llm-agents から取る。
  flake.modules.homeManager.t3code =
    { inputs, pkgs, ... }:
    {
      # client-settings.json は app も書くので、activation でここの値だけを上書きで混ぜる
      # (mutableClientSettings の既定)。package は `t3` CLI (既定は nixpkgs の古い
      # t3code)。app が初回起動で ~/.local/bin に置く shim は nix 版では作られない。
      programs.t3code = {
        enable = true;
        package = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.t3code;
        clientSettings = {
          # Enter は改行、mod+Enter で送る
          sendShortcut = "mod-enter";
        };
      };

      home.packages = [
        inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.t3code-desktop
      ];
    };
}
