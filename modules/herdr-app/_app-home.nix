{
  lib,
  runCommand,
  fetchurl,
  writeText,
  jq,
  python3,
  # 同梱の mod を写す元の tag。_package.nix の version と揃える。
  appVersion,
  # inbox (./mods/inbox) が Slack の依頼と commitment (自分への約束) を読み書き
  # する、aw-secretary の API の URL。無ければ null。
  commitmentsUrl ? null,
  # 下端の bar (./mods/limit-status) が読む、Claude Code の利用上限の file の list と、
  # Codex の利用上限を訊く herdr-usage-codex の path。
  claudeUsage ? [ ],
  codexUsage ? null,
}:
let
  # app 同梱の layout と mod は起動のたびに上書きされ、手を入れられない
  # (defaults/AGENTS.md)。手を入れた写しを自分の名前で持つ: main layout の写しが
  # lycoreco、tabs と workspace-chrome と pane と workspace-status の写しが panel-tabs と
  # bare-chrome と titled-pane と limit-status。agents は継承して cheki-agents にする
  # (下の組み立て)。写しを repo に置くと bump のたびに写し直しになるので、同じ tag の
  # 原本を取ってきて差分だけ当てる。原本が変わって差分が当たらなくなったら build が落ちる。
  # hash は bump のたびに書き換える。
  upstream =
    version: path: hash:
    fetchurl {
      url = "https://raw.githubusercontent.com/herdrdev/herdr-app/v${version}/defaults/${path}";
      inherit hash;
    };

  # main layout の原本だけは 0.1.16 に留める。0.1.19 からの main layout は sheet-side / sheet-tabs / sheet-pane で組まれ、brand と status の block を持たない
  # lycoreco はその部品をほぼ全て自前の mod に差し替えるので、旧来の mod (tabs、agents、pane、workspace-chrome、workspace-status) で組む骨格を使う
  # 自分の layout が旧来の mod を使う事は defaults/AGENTS.md で認められている
  mainLayout = upstream "0.1.16" "layouts/main.json" "sha256-tEONr88ao3mw0ItiqXrzezG7Y7n/nlU30YSKjyIb6n8=";
  tabsMod = upstream appVersion "mods/tabs/main.js" "sha256-8IDeCL2xjkndsDnqD/GGupxlkf4kKyhbgYSnk+GQ6o4=";
  chromeMod = upstream appVersion "mods/workspace-chrome/main.js" "sha256-pNHLMATo+d1KSmnYHMl1cIBxFLlfe9hRZhlXRkUtJtc=";
  paneMod = upstream appVersion "mods/pane/main.js" "sha256-N6LVbnpC2h0fBNvokBSoc/fSE5anAIpZIKVKteMIpFc=";
  agentsMod = upstream appVersion "mods/agents/main.js" "sha256-uprt+aPG9RgIANq3MY7jGTvvRKaqQP4jgd9v0absuk8=";
  statusMod = upstream appVersion "mods/workspace-status/main.js" "sha256-dGjUN3p9ofGmPdTpu/rYtO+aN+wwRzR7X6RcMgECDo8=";

  # 左バーの Agents の一覧 (./mods/cheki-agents) の丸い字、M PLUS Rounded 1c。
  # 2026-11-12 の版 (v1.060) は冷ます日数に満たないので、その前の commit に留める。
  roundedFonts =
    lib.mapAttrsToList
      (
        weight: hash:
        fetchurl {
          url = "https://raw.githubusercontent.com/google/fonts/84efd8ad78c3710ad14bd909e3bc407151885628/ofl/mplusrounded1c/MPLUSRounded1c-${weight}.ttf";
          inherit hash;
        }
      )
      {
        Medium = "sha256-rf3htrrlhxnE4BRGEqlCMucvxcplXEciFl/ojQZSGnA=";
        Bold = "sha256-w1hjBYTo4tj71hIdD0aTJV/+9tHm1PNEH9blqWOhH54=";
        ExtraBold = "sha256-jnwVkB3Kh/FFGzVt2llPfQkrolKl3MR9p0UjokJJPDY=";
      };

  # チェキの下の縁の字を、傾けた svg にする (./mods/cheki-agents/memo.py)。
  memoPython = python3.withPackages (ps: [ ps.fonttools ]);

  # mod は nix の設定を知らないので、module として渡す。inbox と、その中身を
  # 取りに行く panel-tabs の両方に置く。
  inboxEnv = writeText "herdr-inbox-env.js" ''
    export const COMMITMENTS = ${builtins.toJSON commitmentsUrl};
  '';
  limitsEnv = writeText "herdr-limits-env.js" ''
    export const CLAUDE = ${builtins.toJSON claudeUsage};
    export const CODEX = ${builtins.toJSON codexUsage};
  '';
in
# ~/.config/herdr-app にそのまま重ねる木。
runCommand "herdr-app-home"
  {
    nativeBuildInputs = [
      jq
      memoPython
    ];
  }
  ''
    mkdir -p $out/layouts $out/mods/inbox $out/mods/explorer $out/mods/sandbox $out/mods/panel-tabs $out/mods/cheki-agents $out/mods/bare-chrome $out/mods/titled-pane $out/mods/limit-status

    # Inbox: 自分の手を待っている物を並べるモーダル。mod が import する module
    # (feed.js と asks.js と secretary.js と commitments.js と env.js) は link では
    # 置けない: app は mod の folder の外へ辿り着く import を読まない。なので mod
    # ごと、コピーされるこの木に入れる。
    install -m644 ${./mods/inbox/main.js} $out/mods/inbox/main.js
    install -m644 ${./mods/inbox/feed.js} $out/mods/inbox/feed.js
    install -m644 ${./mods/inbox/asks.js} $out/mods/inbox/asks.js
    install -m644 ${./mods/inbox/secretary.js} $out/mods/inbox/secretary.js
    install -m644 ${./mods/inbox/commitments.js} $out/mods/inbox/commitments.js
    install -m644 ${./mods/inbox/mod.json} $out/mods/inbox/mod.json
    install -m644 ${./mods/inbox/inbox.svg} $out/mods/inbox/inbox.svg
    install -m644 ${inboxEnv} $out/mods/inbox/env.js

    # Files: focus している pane の folder から file を辿る dialog (explorer) と、
    # sbx の sandbox を見る dialog (sandbox)。file を辿る所 (browser.js) は同じ物
    # を使う。import する module は link では置けないので、こちらも mod ごと入れる。
    install -m644 ${./mods/explorer/main.js} $out/mods/explorer/main.js
    install -m644 ${./mods/explorer/browser.js} $out/mods/explorer/browser.js
    install -m644 ${./mods/explorer/mod.json} $out/mods/explorer/mod.json
    install -m644 ${./mods/sandbox/main.js} $out/mods/sandbox/main.js
    install -m644 ${./mods/explorer/browser.js} $out/mods/sandbox/browser.js
    install -m644 ${./mods/sandbox/mod.json} $out/mods/sandbox/mod.json

    # agent が今居る folder を task-notes に訊く所 (./task-notes/where.js)。link で置く
    # mod (./herdr-app.nix) もこれを import するので、その folder にもこの木からコピーする。
    for mod in explorer lazygit pr scratchpad tasks; do
      install -Dm644 ${./task-notes/where.js} $out/mods/$mod/where.js
    done

    # layout: 右パネルの stack を tasks だけにし (files は explorer で見る)、タブバーと Agents の一覧と sidebar
    # の頭と pane の header と下端の bar を写しに差し替える。sidebar の足 (Settings と Add machine) は外す:
    # どちらも key と palette から開ける。sidebar の spaces の一覧も外す: space は
    # navigator (./mods/navigator) で移る。
    jq '
      (.. | objects | select(.id? == "tabs") | .content.mod) = "panel-tabs"
      | (.. | objects | select(.id? == "agents") | .content.mod) = "cheki-agents"
      | (.. | objects | select(.id? == "brand") | .content.mod) = "bare-chrome"
      | (.. | objects | select(.id? == "main") | .content.pane.header.content.mod) = "titled-pane"
      | (.. | objects | select(.id? == "status") | .content.mod) = "limit-status"
      | (.. | objects | select(.id? == "sidebar") | .children) |= map(select(.id != "sidebar-footer"))
      | (.. | objects | select(.id? == "sidebar-lists") | .children) |= map(select(.id != "spaces"))
      | (.. | objects | select(.id? == "panel-body"))
          |= (.active = "tasks" | .children = [{id: "tasks", type: "block", content: {mod: "tasks"}}])
    ' ${mainLayout} > $out/layouts/lycoreco.json
    jq -e '
      [.. | objects | select(.id? == "tabs") | .content.mod] == ["panel-tabs"]
      and [.. | objects | select(.id? == "agents") | .content.mod] == ["cheki-agents"]
      and [.. | objects | select(.id? == "brand") | .content.mod] == ["bare-chrome"]
      and [.. | objects | select(.id? == "main") | .content.pane.header.content.mod] == ["titled-pane"]
      and [.. | objects | select(.id? == "status") | .content.mod] == ["limit-status"]
      and ([.. | objects | select(.id? == "sidebar-footer")] | length == 0)
      and [.. | objects | select(.id? == "sidebar-lists") | .children[].id] == ["agents"]
      and [.. | objects | select(.id? == "panel-body") | .children[].id] == ["tasks"]
      and [.. | objects | select(.id? == "panel-body") | .active] == ["tasks"]
    ' $out/layouts/lycoreco.json > /dev/null

    # sidebar の頭: logo と app の名前の代わりに、今の space の名前を出す。spaces の
    # 一覧を外したので、他に出る所が無い。
    { echo 'import { spaces } from "herdr";'; cat ${chromeMod}; } > $out/mods/bare-chrome/main.js
    substituteInPlace $out/mods/bare-chrome/main.js \
      --replace-fail \
        'h_flex().flex_1().gap(8).items_center().child(image("frame/welcome/herdr.png").size(20).rounded(5)).child(div().font_semibold().text_color(t.foreground).child("Herdr"))' \
        'div().flex_1().min_w(0).truncate().font_semibold().text_color(t.foreground).child(spaces().find(s => s.active)?.name ?? "")'
    echo '{ "place": "none", "title": "Sidebar header" }' > $out/mods/bare-chrome/mod.json

    # pane の header: agent の pane は、program の名前 ("Claude Code") ではなく
    # agent が付けた端末の title で呼ぶ。Claude Code は session の名前を title に
    # する。前に付く状態の印は落とす (agents mod の clean と同じ)。title が無い間
    # は program の名前のまま。pane に付けた名前 (pane.rename) は title より優先する。
    install -m644 ${paneMod} $out/mods/titled-pane/main.js
    substituteInPlace $out/mods/titled-pane/main.js \
      --replace-fail \
        'const name = p.name || ((p.program?.agent' \
        'const name = p.name || (p.program?.agent && (p.title ?? "").replace(/^[^\p{L}\p{N}\p{Ps}\p{Pi}]+/u, "").trim()) || ((p.program?.agent'
    echo '{ "place": "none", "title": "Pane header" }' > $out/mods/titled-pane/mod.json

    # 下端の bar: Claude Code と Codex の利用上限の bar (./mods/limit-status/limits.js) を、
    # palette の案内の前に足す。左に並ぶ字を渡し、収まるかを見積もらせる。init を足すので、
    # 原本も init を持ったら build を落とす: class に同じ名前の method が 2 つあると、後の
    # 方だけが黙って使われる。
    if grep -q '^  init(' ${statusMod}; then
      echo "workspace-status mod の原本に init がある: ./mods/limit-status を合わせる" >&2
      exit 1
    fi
    { echo 'import { Limits } from "./limits.js";'; cat ${statusMod}; } > $out/mods/limit-status/main.js
    substituteInPlace $out/mods/limit-status/main.js \
      --replace-fail \
        'export default class WorkspaceStatus extends View {' \
        'export default class WorkspaceStatus extends View { init(_props, cx) { this.limits = new Limits(cx); }' \
      --replace-fail \
        'return h_flex().size_full()' \
        'return h_flex().id("limit-status").on_size_change((size, cx) => this.limits.resize(size, cx)).size_full()' \
      --replace-fail \
        '.child(div().flex_1())' \
        '.child(div().flex_1()).children(this.limits.view(t, [space?.machine ?? "This computer", space?.branch ?? "", list.length + " agents", needs > 0 ? "· " + needs + " needs you" : "", this.hint(t)]))'
    install -m644 ${./mods/limit-status/limits.js} $out/mods/limit-status/limits.js
    install -m644 ${limitsEnv} $out/mods/limit-status/env.js
    echo '{ "place": "none", "title": "Status bar" }' > $out/mods/limit-status/mod.json

    # Agents の一覧 (./mods/cheki-agents): 同梱の agents mod を継承して、広い時の
    # 見た目だけを描き直す。原本は手を入れずに upstream.js として置き、継承する
    # 側が使う関数を export で足す。原本でそれらの名前が変わったら build を落とす。
    # 返事を待っている agent の質問の抜粋 (./mods/inbox/asks.js) は Inbox と分け
    # 合う。画面を読みに行くのは、いつも出ているこちら。
    install -m644 ${agentsMod} $out/mods/cheki-agents/upstream.js
    for decl in 'const narrow = ' 'function title(' 'function leadPanes(' 'const kidStatus = ' 'const RANK = ' 'const sortOf = ' \
      '  track(list, now) {' '  migratePins(all) {' '  since(a) {' '  rank(a) {' '  tree(all, addr, lead = []) {' '  subRow(t, s, shown, compact) {' 'this.folded = new Set();'; do
      grep -qF "$decl" $out/mods/cheki-agents/upstream.js \
        || { echo "agents mod の原本に '$decl' が無い: ./mods/cheki-agents/main.js を合わせる" >&2; exit 1; }
    done
    echo 'export { narrow, title, leadPanes, kidStatus, RANK, sortOf };' >> $out/mods/cheki-agents/upstream.js
    install -m644 ${./mods/cheki-agents/main.js} $out/mods/cheki-agents/main.js
    install -m644 ${./mods/cheki-agents/phone.svg} $out/mods/cheki-agents/phone.svg
    install -m644 ${./mods/cheki-agents/zzz.svg} $out/mods/cheki-agents/zzz.svg
    install -m644 ${./mods/cheki-agents/dots.svg} $out/mods/cheki-agents/dots.svg
    # 色と字と状態の印 (./mods/cheki-agents/lycoreco.js) は、右パネルの Tasks と分け合う。
    # Tasks は link で置く mod (./herdr-app.nix) なので、その folder にもこの木からコピーする。
    install -m644 ${./mods/cheki-agents/lycoreco.js} $out/mods/cheki-agents/lycoreco.js
    install -Dm644 ${./mods/cheki-agents/lycoreco.js} $out/mods/tasks/lycoreco.js
    install -m644 ${./mods/inbox/asks.js} $out/mods/cheki-agents/asks.js
    # 丸い字。app は mod の fonts から読むので、system には入れない。
    ${lib.concatMapStringsSep "\n" (
      font: "install -Dm644 ${font} $out/mods/cheki-agents/fonts/${font.name}"
    ) roundedFonts}
    # この版の Bold だけ family の名前が "Rounded Mplus 1c Bold" で、Medium と ExtraBold
    # ("Rounded Mplus 1c") と別の family になり、太さで選べない。v1.060 で原本が直したのと
    # 同じく揃える。
    python3 -I -c '
    import os, sys
    from fontTools.ttLib import TTFont
    font = TTFont(sys.argv[1])
    for record in font["name"].names:
        if record.nameID == 1:
            record.string = "Rounded Mplus 1c"
    font.save(sys.argv[1] + ".tmp")
    os.replace(sys.argv[1] + ".tmp", sys.argv[1])
    ' $out/mods/cheki-agents/fonts/MPLUSRounded1c-Bold.ttf
    # チェキの下の縁の字 (LycoReco と日付)。gpui では字を回せないので、字の形を枠と
    # 同じ傾き (度、負は左回り) に回した svg にしておく。main.js も傾きを memo.js から読む。
    python3 -I ${./mods/cheki-agents/memo.py} \
      $out/mods/cheki-agents/fonts/MPLUSRounded1c-Bold.ttf $out/mods/cheki-agents/fonts/MPLUSRounded1c-Medium.ttf \
      -2 $out/mods/cheki-agents
    echo '{ "place": "none", "title": "Agents" }' > $out/mods/cheki-agents/mod.json

    # タブバー: Files と Changes のボタンを外し、Tasks のボタンを足す。開いていた
    # パネルを space ごとに覚える処理も Tasks だけを通す。その隣に Inbox を開く
    # ボタンも足す。Inbox の中身を数分おきに取りに行くのもここ (./mods/inbox/feed.js):
    # モーダルは開いている間しか生きていないので、いつも出ているタブバーに持たせる。
    { echo 'import { start as startInbox, button as inboxButton } from "./inbox.js";'; cat ${tabsMod}; } > $out/mods/panel-tabs/main.js
    install -m644 ${./mods/inbox/feed.js} $out/mods/panel-tabs/inbox.js
    install -m644 ${inboxEnv} $out/mods/panel-tabs/env.js
    substituteInPlace $out/mods/panel-tabs/main.js \
      --replace-fail \
        'init() {' \
        'init(_props, cx) { startInbox(cx);' \
      --replace-fail \
        'const enabled = shared("workspace.panels") ?? ["files", "changes"];' \
        'const enabled = (shared("workspace.panels") ?? ["changes"]).filter(p => p !== "files");' \
      --replace-fail \
        'enabled.includes(stored) ? stored : null' \
        'stored === "tasks" ? stored : null' \
      --replace-fail \
        '.when(enabled.includes("changes"), el => el.child(panelButton("changes", "Changes", "mods/changes/changes.svg")))' \
        '.child(panelButton("tasks", "Tasks", "mods/tasks/tasks.svg")).child(inboxButton(t))'
    echo '{ "place": "none", "title": "Tabs" }' > $out/mods/panel-tabs/mod.json
  ''
