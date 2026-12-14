{
  # herdr-app の端末で動く Claude Code を、reboot や core の停止の後に同じ会話で起こし直させる (./claude-resume/claude-resume.py)
  # Claude Code は自分では OSC 7577 を出さないので、hook から出す (herdrdev/herdr-core#510)
  # sbx の sandbox の中の Claude Code には host の hook を渡さないので、task-notes watch (./task-notes.nix) が sbx の起動と turn の終わりに host から伝える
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
      # sbx の端末が失われた後に、core が走らせる物。sbx を元と同じ引数で起こし直して、同じ session を開く
      # sbx の CLI は daemon が居ないと呼んだ端末の中に daemon を起こし、その daemon は端末を閉じると herdr-core に kill される (../sbx/sbx.nix)
      # core は login より前に起きて端末を戻す事があるので、user service の daemon が上がるのを待つ
      sbx-resume = pkgs.writeShellApplication {
        name = "herdr-sbx-resume";
        text = ''
          if [ $# -lt 2 ]; then
            echo "usage: herdr-sbx-resume <session id> <sbx の引数>..." >&2
            exit 2
          fi
          session=$1
          shift
          if ! systemctl --user is-active --quiet sbx-daemon; then
            echo "herdr-sbx-resume: sbx-daemon が上がるのを待っている" >&2
            until systemctl --user is-active --quiet sbx-daemon; do
              sleep 2
            done
          fi
          exec sbx "$@" -- --resume "$session"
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
      # herdr-claude-resume は task-notes が、herdr-sbx-resume は core が PATH から呼ぶ。sbx の daemon は systemd の user service で動かすので、Linux だけ
      home.packages = [ claude-resume ] ++ lib.optional pkgs.stdenv.hostPlatform.isLinux sbx-resume;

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
