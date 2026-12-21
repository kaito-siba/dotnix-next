{
  # GUI front end for coding agents (Claude Code / Codex). nixpkgs の t3code は
  # 追従が遅いので llm-agents から取る。
  flake.modules.homeManager.t3code =
    { inputs, pkgs, ... }:
    {
      home.packages =
        let
          llm-agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
        in
        [
          llm-agents.t3code-desktop
          # `t3` CLI。app が初回起動で ~/.local/bin に置く shim は nix 版では
          # 作られないので、こちらで入れる。
          llm-agents.t3code
        ];
    };
}
