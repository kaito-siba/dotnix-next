{
  # GitHub App の Device Flow で 8 時間だけ効く user access token を出す。
  # token は keyring (gnome-keyring の Secret Service) に置かれる。
  # ~/.config/ghtkn/ghtkn.yaml は GitHub App の client_id が要るので、
  # `ghtkn init` で作って手で書く。
  flake.modules.homeManager.ghtkn =
    { pkgs, lib, ... }:
    {
      home.packages = [ pkgs.ghtkn ];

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
            --add-flags "exec --continue-on-error -e GH_TOKEN -- ${lib.getExe pkgs.gh}"
        '';
      };
      programs.git.settings.credential."https://github.com".helper = [
        "" # 下位の config で設定された helper をリセットする
        "!${lib.getExe pkgs.ghtkn} git-credential"
      ];
    };
}
