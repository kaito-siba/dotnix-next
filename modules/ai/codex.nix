{
  # OpenAI Codex CLI, plus its home directory config and bubblewrap for
  # sandboxed runs.
  #
  # claude-code などと揃えて llm-agents から取る。冷却期間は llm-agents の
  # commit 固定で担保している (flake.nix)。
  flake.modules.homeManager.ai =
    {
      inputs,
      lib,
      pkgs,
      ...
    }:
    {
      home.packages = [
        inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.codex
      ]
      # bubblewrap は Linux 専用。darwin では codex が Seatbelt を使う。
      ++ lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.bubblewrap;

      home.file.".codex/" = {
        source = ./codex-home;
        recursive = true;
      };
    };
}
