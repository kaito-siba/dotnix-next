{
  # herdr-app の端末で動く Claude Code を、reboot や core の停止の後に同じ会話で起こし直させる (./claude-resume/claude-resume.py)
  # Claude Code は自分では OSC 7577 を出さないので、hook から出す (herdrdev/herdr-core#510)
  # sbx の sandbox の中の Claude Code には host の hook を渡さないので、対象にならない
  flake.modules.homeManager.herdr-app =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    let
      # ps は PATH の物を使う: NixOS では system の procps、macOS では /bin/ps
      claude-resume = pkgs.writeShellApplication {
        name = "herdr-claude-resume";
        text = ''
          exec ${pkgs.python3}/bin/python3 -I ${./claude-resume/claude-resume.py} "$@"
        '';
      };
      # SessionStart で /resume や /clear の後の session を、Stop で最初の発言のあった新しい session を伝える
      hook = {
        hooks = [
          {
            type = "command";
            command = lib.getExe claude-resume;
            timeout = 10;
          }
        ];
      };
    in
    {
      # ~/.claude/settings.json は Claude Code も他の tool も書くので、自分の hook だけを足す。store の path が変わるので、前に足した分は消してから足し直す
      home.activation.setClaudeResumeHook = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        settings="${config.home.homeDirectory}/.claude/settings.json"
        current='{}'
        if [ -e "$settings" ]; then
          current=$(${pkgs.coreutils}/bin/cat "$settings")
        fi
        if merged=$(${pkgs.jq}/bin/jq --argjson hook ${lib.escapeShellArg (builtins.toJSON hook)} '
          reduce ("SessionStart", "Stop") as $event (.;
            .hooks[$event] = ((.hooks[$event] // [])
              | map(select((.hooks // []) | all((.command // "") | test("/bin/herdr-claude-resume$") | not)))
              | . + [$hook]))
        ' <<<"$current"); then
          if [ "$merged" != "$(${pkgs.jq}/bin/jq . <<<"$current")" ]; then
            tmp=$(${pkgs.coreutils}/bin/mktemp)
            printf '%s\n' "$merged" >"$tmp"
            run ${pkgs.coreutils}/bin/install -Dm600 "$tmp" "$settings"
            ${pkgs.coreutils}/bin/rm -f "$tmp"
          fi
        else
          echo "herdr-claude-resume: $settings を JSON として読めないので、hook を足さなかった" >&2
        fi
      '';
    };
}
