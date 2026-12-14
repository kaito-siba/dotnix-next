"""herdr の端末で動く Claude Code の、起こし直し方 (claude --resume <session id>) を herdr-core に伝える。

Claude Code の SessionStart と Stop の hook から呼ばれる。core は OSC 7577 で伝えられた argv を、keep の
端末が失われた時 (reboot、crash、core の停止) に同じ pane で走らせる。報告の形は herdr-core の
crates/herdr-core/src/resume/protocol.rs に従う:

  ESC ] 7577 ; pid=<owner>:time=<unix 秒>:argv=<base64>,...:cwd=<base64>:mac=<sha256 hex> BEL

mac は `pid=...:cwd=...` の部分と ":" と OSC7577_TOKEN を続けた物の SHA-256。core は time が 60 秒より
ずれた報告を捨てる。owner の process が終わると 2 秒で記録を消すので、/exit で閉じた session は戻らない。

OSC7577_TOKEN は herdr-core 0.1.23 以上が端末に渡す。TUI の herdr と sbx の sandbox の中には無いので、
そこでは何もしない。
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


def main():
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
    body = f"pid={pid}:time={int(time.time())}:argv={b64('claude')},{b64('--resume')},{b64(session)}"
    cwd = event.get("cwd")
    if cwd and os.path.isabs(cwd):
        body += f":cwd={b64(cwd)}"
    mac = hashlib.sha256(f"{body}:{token}".encode()).hexdigest()
    with open(f"/dev/{tty}", "wb", buffering=0) as out:
        out.write(f"\x1b]7577;{body}:mac={mac}\x07".encode())


if __name__ == "__main__":
    try:
        main()
    except (OSError, subprocess.CalledProcessError) as error:
        # hook の失敗で Claude Code の turn を止めない
        print(f"herdr-claude-resume: {error}", file=sys.stderr)
