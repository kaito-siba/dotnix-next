{
  # GUI front end for coding agents (Claude Code / Codex / Antigravity /
  # OpenCode). nixpkgs の t3code は追従が遅いので llm-agents から取る。
  flake.modules.homeManager.t3code =
    { inputs, pkgs, ... }:
    let
      llm-agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
    in
    {
      # client-settings.json は app も書くので、activation でここの値だけを上書きで混ぜる
      # (mutableClientSettings の既定)。package は `t3` CLI (既定は nixpkgs の古い
      # t3code)。app が初回起動で ~/.local/bin に置く shim は nix 版では作られない。
      programs.t3code = {
        enable = true;
        package = llm-agents.t3code;
        clientSettings = {
          # Enter は改行、mod+Enter で送る
          sendShortcut = "mod-enter";
        };
        # Antigravity と OpenCode は既定で無効。settings.json も server が書くので、
        # この値だけを混ぜる。
        userSettings.providerInstances = {
          # Google への sign-in は host ごとに app の provider 設定から行う。
          antigravity = {
            driver = "antigravity";
            enabled = true;
          };
          # binary は modules/ai/opencode.nix。無料 model 以外の認証は host ごとに
          # `opencode auth login` で行う。
          opencode = {
            driver = "opencode";
            enabled = true;
          };
        };
      };

      home.packages = [
        llm-agents.t3code-desktop
        # t3code の wrapper は agy を PATH に足さないので、profile に入れて server に
        # 見つけさせる。app の設定画面から入れる版 (~/.t3 に落ちる) があるとそちらが
        # 優先され、llm-agents の固定が効かなくなる。
        llm-agents.antigravity-cli
      ];
    };
}
