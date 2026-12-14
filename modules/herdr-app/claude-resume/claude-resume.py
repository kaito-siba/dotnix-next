"""herdr の端末で動く Claude Code の、起こし直し方を herdr-core に伝える。

  herdr-claude-resume                    Claude Code の SessionStart と Stop の hook。claude --resume <session id> を伝える
  herdr-claude-resume sbx <t> [session]  端末 t の sbx の sandbox の中の session を、herdr-sbx-resume で伝える。
                                         session を省くと、sbx の引数の -- --resume <id> から取る。
                                         task-notes watch が、sbx の起動と turn の終わりに呼ぶ

core は OSC 7577 で伝えられた argv を、keep の端末が失われた時 (reboot、crash、core の停止) に同じ pane で
走らせる。報告の形は herdr-core の crates/herdr-core/src/resume/protocol.rs に従う:

  ESC ] 7577 ; pid=<owner>:time=<unix 秒>:argv=<base64>,...:cwd=<base64>:mac=<sha256 hex> BEL

mac は `pid=...:cwd=...` の部分と ":" と OSC7577_TOKEN を続けた物の SHA-256。core は time が 60 秒より
ずれた報告を捨てる。owner の process が終わると 2 秒で記録を消すので、/exit で閉じた session は戻らない。

OSC7577_TOKEN は herdr-core 0.1.23 以上が端末に渡す。TUI の herdr には無いので、そこでは何もしない。
sandbox の中にも渡さない。token があれば、sandbox が host で走るコマンドを core に登録できてしまう。
なので sandbox の中の Claude Code の分は、host の sbx の process を owner にして host から伝える。
"""

import base64
import hashlib
import json
import os
import re
import subprocess
import sys
import time

# nixpkgs の claude-code は makeWrapper で包まれ、本体の comm は .claude-wrapped になる
CLAUDE = re.compile(r"^\.?claude(-wrapped)?$")
# sandbox の中の session id は、sandbox が書ける folder の file 名から来る。sbx の引数に渡すので形を絞る
SESSION_ID = re.compile(r"^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$")


def b64(s):
    return base64.b64encode(s.encode()).decode()


def processes():
    """pid -> (ppid, tty, comm, args)。/proc の無い macOS でも読めるよう ps を使う"""
    out = subprocess.run(
        ["ps", "-A", "-o", "pid=,ppid=,tty=,comm=,args="],
        capture_output=True, text=True, check=True,
    ).stdout
    table = {}
    for line in out.splitlines():
        parts = line.split(None, 4)
        if len(parts) < 4:
            continue
        pid, ppid, tty, comm = parts[:4]
        table[int(pid)] = (int(ppid), tty, os.path.basename(comm), parts[4] if len(parts) > 4 else "")
    return table


def owner():
    """hook を起こした Claude Code の pid と、その tty の device 名。対話の session でなければ None

    hook は制御端末を持たず /dev/tty を開けないので、claude 本体の tty へ書く。
    task-notes の要約のような claude -p は tty を持たないので、一番近い claude の祖先で判断し、その上の対話の
    claude には遡らない。遡ると、要約の session を対話の claude の物として報告してしまう。
    """
    table = processes()
    pid = os.getppid()
    for _ in range(16):
        entry = table.get(pid)
        if entry is None:
            return None
        ppid, tty, comm, args = entry
        if CLAUDE.match(comm):
            if tty in ("?", "??") or re.search(r"(^|\s)(-p|--print)(\s|$)", args):
                return None
            return pid, tty
        pid = ppid
    return None


def conversed(transcript):
    """claude --resume で開ける session か。transcript は発言の前から mode や permission-mode の entry で作られる"""
    try:
        with open(transcript, "rb") as f:
            return any(b'"type":"user"' in line for line in f)
    except OSError:
        return False


def send(pid, tty, token, argv, cwd):
    body = f"pid={pid}:time={int(time.time())}:argv={','.join(b64(a) for a in argv)}"
    if cwd and os.path.isabs(cwd):
        body += f":cwd={b64(cwd)}"
    mac = hashlib.sha256(f"{body}:{token}".encode()).hexdigest()
    with open(tty, "wb", buffering=0) as out:
        out.write(f"\x1b]7577;{body}:mac={mac}\x07".encode())


def hook():
    token = os.environ.get("OSC7577_TOKEN")
    if not token or os.environ.get("TASK_NOTES_SUMMARY"):
        return
    try:
        event = json.load(sys.stdin)
    except ValueError:
        return
    # sub-agent の SessionStart は親と同じ端末で起きる
    if event.get("agent_id"):
        return
    session = event.get("session_id")
    transcript = event.get("transcript_path")
    if not session or not transcript or not conversed(transcript):
        return
    found = owner()
    if found is None:
        return
    pid, tty = found
    send(pid, f"/dev/{tty}", token, ["claude", "--resume", session], event.get("cwd"))


def sandbox_name(args, cwd):
    """sbx run の引数か、workspace の folder から決めた sandbox の名前。決まらなければ None"""
    boxes = json.loads(subprocess.run(["sbx", "ls", "--json"], capture_output=True, text=True, check=True).stdout)
    names = {box.get("name") for box in boxes} - {None}
    for i, arg in enumerate(args):
        if arg == "--name" and i + 1 < len(args):
            return args[i + 1] if args[i + 1] in names else None
        if arg.startswith("--name="):
            name = arg.split("=", 1)[1]
            return name if name in names else None
    # 位置引数は agent の名前か sandbox の名前のどちらか
    for arg in args:
        if arg in names:
            return arg
    # workspace は "host の path[:中の path][:ro]" の形で、最初の物が sbx を起こした folder
    rooted = [box["name"] for box in boxes if (box.get("workspaces") or [""])[0].split(":")[0] == cwd]
    return rooted[0] if len(rooted) == 1 else None


def resume_args(argv, cwd):
    """端末で動いている sbx を、同じ sandbox に入り直させる sbx の引数。agent の引数 (-- の後) は含めない。決まらなければ None"""
    # 包まれた sbx は argv の先頭に interpreter が来るので、basename が sbx の所から読む
    start = next((i for i, arg in enumerate(argv) if os.path.basename(arg) == "sbx"), None)
    if start is None:
        return None
    args = argv[start + 1:]
    if "--" in args:
        args = args[:args.index("--")]
    if "--cloud" in args:
        return None
    # sbx env run は folder の sbxenv.yaml から sandbox を決め、host 側の lifecycle コマンドや MCP も起こすので、同じ引数で入り直す
    if args[:2] == ["env", "run"]:
        return args
    # sbx run の agent の位置引数は、sandbox が既にあると選ぶ prompt を出すので、名前で入り直す
    if args[:1] == ["run"]:
        name = sandbox_name(args[1:], cwd)
        return ["run", "--name", name] if name else None
    return None


def argv_session(argv):
    """sbx に渡した agent の引数 (-- の後) にある --resume の session id"""
    if "--" not in argv:
        return None
    rest = argv[argv.index("--") + 1:]
    for i, arg in enumerate(rest):
        if arg in ("--resume", "-r") and i + 1 < len(rest):
            return rest[i + 1]
        if arg.startswith("--resume="):
            return arg.split("=", 1)[1]
    return None


def sbx(terminal, session=None):
    out = subprocess.run(["hc", "get", terminal, "--json"], capture_output=True, text=True, check=True).stdout
    fg = json.loads(out).get("foreground") or {}
    pid = fg.get("pid")
    if fg.get("name") != "sbx" or not pid:
        return
    if session is None:
        session = argv_session(fg.get("argv") or [])
    if not session or not SESSION_ID.match(session):
        return
    with open(f"/proc/{pid}/environ", "rb") as f:
        env = dict(e.split(b"=", 1) for e in f.read().split(b"\0") if b"=" in e)
    token = env.get(b"OSC7577_TOKEN", b"").decode()
    tty = os.readlink(f"/proc/{pid}/fd/0")
    if not token or not tty.startswith("/dev/pts/"):
        return
    args = resume_args(fg.get("argv") or [], fg.get("cwd"))
    if args:
        send(pid, tty, token, ["herdr-sbx-resume", session, *args], fg.get("cwd"))


if __name__ == "__main__":
    try:
        if sys.argv[1:2] == ["sbx"] and len(sys.argv) in (3, 4):
            sbx(*sys.argv[2:])
        else:
            hook()
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        # hook の失敗で Claude Code の turn を止めない
        print(f"herdr-claude-resume: {error}", file=sys.stderr)
