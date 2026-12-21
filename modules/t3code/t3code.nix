{
  # GUI front end for coding agents (Claude Code / Codex). nixpkgs の t3code は
  # 追従が遅いので llm-agents から取る。
  flake.modules.homeManager.t3code =
    { inputs, pkgs, ... }:
    {
      # client-settings.json は app も書くので、activation でここの値だけを上書きで混ぜる
      # (mutableClientSettings の既定)。package は下で入れるので、module には入れさせない
      # (既定は nixpkgs の古い t3code)。
      programs.t3code = {
        enable = true;
        package = null;
        clientSettings = {
          # Enter は改行、mod+Enter で送る
          sendShortcut = "mod-enter";
        };
      };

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
