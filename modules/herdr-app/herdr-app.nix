{ config, ... }:
let
  fonts = config.flake.meta.fonts;
in
{
  # Herdr の desktop app (herdrdev/herdr-app) と、その端末を動かす herdr-core。
  # shell モジュールの herdr (TUI, herdrdev/herdr) とは別物で、コマンド名
  # (herdr-app / herdr-core / hc) も設定の置き場 (~/.config/herdr-app,
  # ~/.config/herdr-core) も重ならないので併存できる。
  flake.modules.homeManager.herdr-app =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    let
      cfg = config.herdr-app;
      herdr-core = pkgs.callPackage ./_core.nix { };
      herdr-app = pkgs.callPackage ./_package.nix { inherit herdr-core; };
      # 下端の bar に出す利用上限を取ってくる物 (./_usage.nix) と、Claude Code が書く file。
      # file は host の分と、sbx の sandbox の中の分がある。
      # sandbox の ~/.claude/projects には、~/.sbxenv.yaml の additionalWorkspaces で
      # host の ~/.local/state/sbx-claude/projects を mount している。
      hostUsageFile = "${config.xdg.stateHome}/herdr-usage/claude.json";
      sandboxUsageFile = "${config.home.homeDirectory}/.local/state/sbx-claude/projects/.herdr-usage/claude.json";
      usage = pkgs.callPackage ./_usage.nix { claudeFile = hostUsageFile; };

      # app home に重ねる layout (lycoreco) と mod の木。組み立ては ./_app-home.nix。
      # Agents の一覧の下のチェキには絵を入れられる: 画像は repo に入れず、
      # ~/.config/herdr-app/backgrounds/sidebar.png に置く (./mods/cheki-agents)。
      appHome = pkgs.callPackage ./_app-home.nix {
        appVersion = herdr-app.version;
        commitmentsUrl = cfg.commitmentsUrl;
        claudeUsage = [
          hostUsageFile
          sandboxUsageFile
        ];
        codexUsage = lib.getExe usage.codex;
      };

      # settings.json のうち nix で決める項目。theme は ./themes の名前で、
      # layout が自分の theme を持たない所で使われる。
      settings = {
        theme = {
          light = "lycoreco-chisato";
          dark = "lycoreco-takina";
        };
        font = fonts.coding;
        ui_font = fonts.ui;
      }
      # macOS では署名済みの bundle を wrapper で包めないので、同じ世代の
      # herdr-core をここで固定する (_package.nix)。
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
        core = lib.getExe' herdr-core "herdr-core";
      };

      # keys.json は app の既定値を丸ごと置き換えるので、同梱の既定値に足す形で
      # 作る。既定値は OS で違う (macOS は cmd が主体)。どちらも app の
      # defaults/keys.json と defaults/keys.macos.json の写しで、app を bump
      # したら写し直す。
      defaults = lib.importJSON (
        if pkgs.stdenv.hostPlatform.isDarwin then ./keys.default.macos.json else ./keys.default.json
      );

      # TUI 版 (modules/shell/herdr/config.toml) と同じ prefix。keys.json の
      # キーは空白区切りで sequence になる (herdrdev/herdr-app#833)。
      prefix = "ctrl-space";

      # TUI 版の既定値と config.toml の上書きを合わせた割り当てを、app の
      # コマンドに読み替えたもの。app に相当するコマンドが無いものは移せない:
      # last_pane (;), cycle_pane (o / tab / shift-tab), open_notification_target
      # (shift-o), new_worktree (shift-g)。
      prefixed = {
        # window を閉じても端末は core で動き続けるので、detach に当たる。
        "d" = "window.close";

        "c" = "tab.new";
        "," = "tab.rename";
        "shift-x" = "tab.close";
        "p" = "tab.prev";
        "n" = "tab.next";

        # herdrdev/herdr/discussions/1457
        "ctrl-x" = "pane.close";
        "z" = "pane.zoom";
        "|" = "pane.split:right";
        "\\" = "pane.split:right";
        "-" = "pane.split:down";
        "_" = "pane.split:down";
        "h" = "pane.go:left";
        "j" = "pane.go:down";
        "k" = "pane.go:up";
        "l" = "pane.go:right";
        "shift-h" = "pane.swap:left";
        "shift-j" = "pane.swap:down";
        "shift-k" = "pane.swap:up";
        "shift-l" = "pane.swap:right";

        "shift-n" = "space.new";
        "shift-d" = "space.close";
        "$" = "space.rename";
        "shift-w" = "space.rename";

        # workspace_picker は picker (tab を絞り込んで移動、新しい tab や space
        # も作れる)、goto は自作の navigator (pane を絞り込んで移動) に当てる。
        "w" = "mod.open:picker";
        "s" = "mod.open:navigator";

        # 自作の mod (./mods)。もう一度押すと閉じる。g は git まわりで、
        # nvim の <leader>g に合わせている。
        "shift-p" = "mod.open:scratchpad";
        "g g" = "mod.open:lazygit";
        "g p" = "mod.open:pr";
        # sbx の sandbox の中のファイル、port の公開、通信の許可、負荷を見る。
        "shift-s" = "mod.open:sandbox";
        # focus している pane の folder から file を辿る。
        "f" = "mod.open:explorer";
        # app に copy mode は無いので、選択を動かす command を使う mod で作る。
        "[" = "mod.open:copy-mode";
        # resize mode も無いので、pane.resize を h/j/k/l で呼ぶ mod で作る。
        "r" = "mod.open:resize";
        # synchronize-panes も無いので、今の tab の全ての端末へ key を
        # terminal.send_key で配る mod で作る。
        "shift-y" = "mod.open:sync";
        # 自分の手を待っている物 (agent、Slack、commitment、CI) を並べる。
        "i" = "mod.open:inbox";

        # settings は既定値の key (ctrl-,、macOS は cmd-,) で開く。
        "b" = "layout.toggle:sidebar";
        "?" = "app.help";
      }
      // lib.genAttrs (map toString (lib.range 1 9)) (n: "tab.select:${n}");
    in
    {
      options.herdr-app.commitmentsUrl = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "http://albiflora:8793";
        description = "Inbox に Slack の依頼と commitment (自分への約束) を出して片付ける時の、aw-secretary serve の API の URL (kaito-siba/aw-secretary)";
      };

      config = {
        home.packages = [
          herdr-core
          herdr-app
          usage.statusline
        ];

        # mod と layout は symlink では置けない: app は mod の asset を app home
        # の外へ辿らずに読み (gpui-kit の AppAssets)、layout には自分でも書く。
        # なので実体をコピーする。中身が同じなら触らない (書くたびに mod が
        # reload される)。入れた後は一度 layout を切り替える:
        #   herdr-app do layout.switch --name lycoreco
        # link の張り替えの後に動かす: 前の世代が同じ場所に link を置いていると、
        # 中身が同じに見えてコピーを飛ばし、その後で link だけが消される。
        home.activation.installHerdrAppHome = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
          app_home="${config.xdg.configHome}/herdr-app"
          (
            cd ${appHome}
            ${pkgs.findutils}/bin/find . -type f -print0 | while IFS= read -r -d "" file; do
              if ! ${pkgs.diffutils}/bin/cmp -s "$file" "$app_home/$file"; then
                run ${pkgs.coreutils}/bin/install -Dm644 "$file" "$app_home/$file"
              fi
            done
          )
        '';

        # app は mod を読む時に、その folder へ jsconfig.json と gpui-kit.d.ts を
        # 書き出す。folder ごと store への link にすると書けないので、recursive で
        # ファイル単位の link にする。import される module は link では読めないので、
        # where.js は ./_app-home.nix の木からコピーする。
        xdg.configFile."herdr-app/mods/scratchpad" = {
          source = ./mods/scratchpad;
          recursive = true;
        };
        xdg.configFile."herdr-app/mods/pr" = {
          source = ./mods/pr;
          recursive = true;
        };
        xdg.configFile."herdr-app/mods/lazygit" = {
          source = ./mods/lazygit;
          recursive = true;
        };
        xdg.configFile."herdr-app/mods/navigator" = {
          source = ./mods/navigator;
          recursive = true;
        };
        # 右パネルの Tasks。layout とタブバーへの組み込みは ./_app-home.nix、出す要約を
        # 書く側は ./task-notes.nix。Inbox (./mods/inbox) は ./_app-home.nix が置く。
        xdg.configFile."herdr-app/mods/tasks" = {
          source = ./mods/tasks;
          recursive = true;
        };
        xdg.configFile."herdr-app/mods/copy-mode" = {
          source = ./mods/copy-mode;
          recursive = true;
        };
        xdg.configFile."herdr-app/mods/resize" = {
          source = ./mods/resize;
          recursive = true;
        };
        xdg.configFile."herdr-app/mods/sync" = {
          source = ./mods/sync;
          recursive = true;
        };

        # リコリス・リコイルの千束 (light) とたきな (dark) の theme。差し色と
        # 状態の色は公式サイトの各キャラの色: 千束 #f0555a、たきな #2a96fa、
        # ミズキ #00b4aa、クルミ #ffe76c、ミカ #7a5668。端末の文字になる色は、
        # 地の上で読めるように濃さを変えてある。
        xdg.configFile."herdr-app/themes/lycoreco-chisato.json".source = ./themes/lycoreco-chisato.json;
        xdg.configFile."herdr-app/themes/lycoreco-takina.json".source = ./themes/lycoreco-takina.json;

        # settings.json は app も書く (zoom、音、Settings での変更) ので、
        # 丸ごとは置けない。nix で決める項目だけを上書きして、他は残す。
        # 中身が変わらない時は触らない (書くたびに app が読み直す)。
        # Settings の theme picker で選んだ物は layout の側に残り、ここより
        # 優先される。
        home.activation.setHerdrAppSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          settings="${config.xdg.configHome}/herdr-app/settings.json"
          current='{}'
          if [ -e "$settings" ]; then
            current=$(${pkgs.coreutils}/bin/cat "$settings")
          fi
          if merged=$(${pkgs.jq}/bin/jq --argjson declared ${lib.escapeShellArg (builtins.toJSON settings)} '. + $declared' <<<"$current"); then
            if [ "$merged" != "$(${pkgs.jq}/bin/jq . <<<"$current")" ]; then
              # /dev/stdin からは install できない: macOS では stat した
              # /dev/stdin (devfs) と開いた fd の inode が食い違い、coreutils が
              # "replaced while being copied" として中止する。一時ファイルを経由する。
              tmp=$(${pkgs.coreutils}/bin/mktemp)
              printf '%s\n' "$merged" >"$tmp"
              run ${pkgs.coreutils}/bin/install -Dm644 "$tmp" "$settings"
              ${pkgs.coreutils}/bin/rm -f "$tmp"
            fi
          else
            echo "herdr-app: $settings を JSON として読めないので、theme と font を書き込まなかった" >&2
          fi
        '';

        xdg.configFile."herdr-app/keys.json".text = builtins.toJSON (
          defaults
          // {
            global =
              defaults.global
              // lib.mapAttrs' (key: action: lib.nameValuePair "${prefix} ${key}" action) prefixed;
          }
        );
      };
    };
}
