{
  # GitHub App の Device Flow で 8 時間だけ効く user access token を出す。
  # refresh token による自動更新は agent backend 限定なので、Linux では
  # agent を systemd user service で常駐させて既定の backend を agent にする。
  # agent はロック状態で起動するため、起動後や更新による再起動後は
  # `ghtkn agent unlock --enable-refresh` で passphrase を入れて開ける
  # (初回のみその後に `ghtkn auth` で refresh token を取得する)。
  # ~/.config/ghtkn/ghtkn.yaml は GitHub App の client_id が要るので、
  # `ghtkn init` で作って手で書く。
  flake.modules.homeManager.ghtkn =
    { pkgs, lib, ... }:
    let
      useAgent = pkgs.stdenv.hostPlatform.isLinux;

      # 環境変数が渡らないサブプロセスや switch 直後の既存シェルでも
      # agent backend を使うよう、未指定時の既定を wrapper で埋める。
      ghtkn =
        if useAgent then
          pkgs.symlinkJoin {
            name = "ghtkn-agent-${pkgs.ghtkn.version}";
            inherit (pkgs.ghtkn) version meta;
            paths = [ pkgs.ghtkn ];
            nativeBuildInputs = [ pkgs.makeWrapper ];
            postBuild = ''
              rm $out/bin/ghtkn
              makeWrapper ${lib.getExe pkgs.ghtkn} $out/bin/ghtkn \
                --set-default GHTKN_BACKEND agent
            '';
          }
        else
          pkgs.ghtkn;
    in
    lib.mkMerge [
      {
        home.packages = [ ghtkn ];

        # github.com への git 認証を gh の OAuth token から ghtkn に切り替える。
        # App を install した repo にしか触れない token にするのが目的なので、
        # gh の helper は残さない。
        programs.gh.gitCredentialHelper.enable = lib.mkForce false;

        # gh は git credential helper を使わないので、PATH 上の gh 自体を
        # ghtkn exec 経由にして GH_TOKEN を渡す。alias だと非対話シェルや
        # 他ツールから呼ばれる gh に効かない。
        # token が取れないときも gh --version や補完が動くよう
        # --continue-on-error で未認証のまま実行させる (gh auth logout 前提)。
        programs.gh.package = pkgs.symlinkJoin {
          name = "gh-ghtkn-${pkgs.gh.version}";
          inherit (pkgs.gh) version meta;
          paths = [ pkgs.gh ];
          nativeBuildInputs = [ pkgs.makeWrapper ];
          postBuild = ''
            rm $out/bin/gh
            makeWrapper ${lib.getExe pkgs.ghtkn} $out/bin/gh \
              ${lib.optionalString useAgent "--set-default GHTKN_BACKEND agent \\"}
              --add-flags "exec --continue-on-error -e GH_TOKEN -- ${lib.getExe pkgs.gh}"
          '';
        };
        programs.git.settings.credential."https://github.com".helper = [
          "" # 下位の config で設定された helper をリセットする
          "!${lib.getExe ghtkn} git-credential"
        ];
      }

      (lib.mkIf useAgent {
        # ghtkn Go SDK を使うツール (aqua / pinact 等) 向けにも環境変数で指定する。
        home.sessionVariables.GHTKN_BACKEND = "agent";
        systemd.user.sessionVariables.GHTKN_BACKEND = "agent";

        # agent を常駐させる。linger が有効なホストではログアウト後も動き続ける。
        # ghtkn が更新された時は新バイナリへ切り替えるため再起動させる (再起動後は
        # ロック状態に戻る)。
        systemd.user.services.ghtkn-agent = {
          Unit.Description = "ghtkn agent";
          Service = {
            ExecStart = "${lib.getExe pkgs.ghtkn} agent start";
            # `ghtkn agent stop` は正常終了 (0) するため always ではなく on-failure にする。
            Restart = "on-failure";
            RestartSec = 5;
          };
          Install.WantedBy = [ "default.target" ];
        };
      })
    ];
}
