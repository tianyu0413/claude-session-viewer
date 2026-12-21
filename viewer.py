#!/usr/bin/env python3
"""本地只读的 Claude Code 会话查看器。

按请求读取本机 Claude 记录或项目内的会话备份，
只监听 127.0.0.1，不联网，不写任何文件，只用 Python 标准库。

用法：python3 viewer.py [--port 8765] [--no-browser]
"""
import argparse
import json
import os
import re
import sys
import threading
import webbrowser
from dataclasses import dataclass
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

ROOT = Path(__file__).resolve().parent
SESSION_DIR = ROOT / "session"
CLAUDE_DIR = Path(os.environ.get("CLAUDE_CONFIG_DIR") or "~/.claude").expanduser().absolute()


@dataclass(frozen=True)
class Source:
    projects: Path
    desktop_index: Path


SOURCES = {
    "official": Source(CLAUDE_DIR / "projects",
                       Path.home() / "Library/Application Support/Claude/claude-code-sessions"),
    "backup": Source(SESSION_DIR / "projects", SESSION_DIR / "claude-code-sessions"),
}
STATIC = ROOT / "static"
STATIC_FILES = {
    "/": ("index.html", "text/html; charset=utf-8"),
    "/app.js": ("app.js", "text/javascript; charset=utf-8"),
    "/highlight.js": ("highlight.js", "text/javascript; charset=utf-8"),
    "/style.css": ("style.css", "text/css; charset=utf-8"),
}
SESSION_ID_RE = re.compile(r"^[0-9a-fA-F-]{8,64}$")
REMINDER_RE = re.compile(r"<system-reminder>.*?</system-reminder>", re.S)
COMMAND_RE = re.compile(r"<command-name>(.*?)</command-name>", re.S)
COMMAND_ARGS_RE = re.compile(r"<command-args>(.*?)</command-args>", re.S)
STDOUT_RE = re.compile(r"<local-command-(stdout|stderr)>(.*?)</local-command-\1>", re.S)
IMAGE_TYPES = {"image/png", "image/jpeg", "image/gif", "image/webp"}
CSP = ("default-src 'self'; img-src 'self' data:; style-src 'self'; script-src 'self'; "
       "connect-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'")


def read_entries(path):
    entries = []
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            try:
                entries.append(json.loads(line))
            except ValueError:
                continue
    return entries


def clean_user_text(text):
    """去掉注入给模型的 system-reminder，把斜杠命令还原成用户输入的样子。"""
    m = COMMAND_RE.search(text)
    if m:
        args = COMMAND_ARGS_RE.search(text)
        return (m.group(1).strip() + " " + (args.group(1).strip() if args else "")).strip()
    return REMINDER_RE.sub("", text).strip()


def user_text(entry):
    """用户亲自输入的文字；工具结果、元消息返回空字符串。"""
    if entry.get("isMeta") or entry.get("isCompactSummary"):
        return ""
    content = entry.get("message", {}).get("content")
    if isinstance(content, str):
        return clean_user_text(content)
    if isinstance(content, list):
        parts = [clean_user_text(b.get("text", "")) for b in content if b.get("type") == "text"]
        return "\n\n".join(p for p in parts if p)
    return ""


def load_desktop_index(source):
    """桌面端侧边栏索引：cliSessionId -> 标题、归档状态、所在账号目录。"""
    index = {}
    if not source.desktop_index.is_dir():
        return index
    for path in source.desktop_index.glob("*/*/local_*.json"):
        try:
            data = json.loads(path.read_text("utf-8"))
        except (OSError, ValueError):
            continue
        cid = data.get("cliSessionId")
        if not cid:
            continue
        info = index.setdefault(cid, {"title": None, "archived": False, "accounts": [], "_at": -1})
        account = f"{path.parent.parent.name[:8]}/{path.parent.name[:8]}"
        if account not in info["accounts"]:
            info["accounts"].append(account)
        at = data.get("lastActivityAt") or 0
        if at > info["_at"]:
            info["_at"] = at
            info["title"] = data.get("title") or info["title"]
            info["archived"] = bool(data.get("isArchived"))
    return index


_summary_cache = {}
_cache_lock = threading.Lock()


def summarize(path):
    st = path.stat()
    key = (st.st_mtime_ns, st.st_size)
    with _cache_lock:
        hit = _summary_cache.get(path)
        if hit and hit[0] == key:
            return hit[1]
    title = first_prompt = cwd = start = end = model = None
    turns = 0
    for e in read_entries(path):
        t = e.get("type")
        ts = e.get("timestamp")
        if ts:
            start = start or ts
            end = ts
        if t == "custom-title" and e.get("customTitle"):
            title = e["customTitle"]
        elif t == "user" and not e.get("isSidechain"):
            cwd = cwd or e.get("cwd")
            text = user_text(e)
            if text:
                turns += 1
                first_prompt = first_prompt or text
        elif t == "assistant" and not e.get("isSidechain"):
            model = e.get("message", {}).get("model") or model
    summary = {"title": title, "firstPrompt": (first_prompt or "")[:200], "cwd": cwd,
               "start": start, "end": end, "turns": turns, "model": model, "size": st.st_size}
    with _cache_lock:
        _summary_cache[path] = (key, summary)
    return summary


def list_sessions(source):
    desktop = load_desktop_index(source)
    sessions = []
    for project in sorted(source.projects.iterdir()):
        if project.is_symlink() or not project.is_dir():
            continue
        for path in project.glob("*.jsonl"):
            if path.is_symlink() or path.name.startswith("agent-"):
                continue
            try:
                s = summarize(path)
            except OSError:
                continue
            if not s["turns"]:
                continue
            sid = path.stem
            d = desktop.get(sid, {})
            cwd = s["cwd"] or ""
            sessions.append({
                "id": sid,
                "project": project.name,
                "cwd": cwd,
                "noFolder": "/scratch-workspaces/" in cwd,
                "title": d.get("title") or s["title"] or s["firstPrompt"][:60] or "（无标题）",
                "firstPrompt": s["firstPrompt"],
                "start": s["start"],
                "end": s["end"],
                "turns": s["turns"],
                "model": s["model"],
                "size": s["size"],
                "archived": d.get("archived", False),
                "accounts": d.get("accounts", []),
                "inDesktop": bool(d),
            })
    sessions.sort(key=lambda s: s["end"] or "", reverse=True)
    return sessions


def result_payload(block):
    """把 tool_result 的内容整理成 {text, images, isError}。"""
    content = block.get("content")
    texts, images = [], []
    if isinstance(content, str):
        texts.append(content)
    elif isinstance(content, list):
        for b in content:
            bt = b.get("type")
            if bt == "text":
                texts.append(b.get("text", ""))
            elif bt == "image":
                src = b.get("source", {})
                if src.get("type") == "base64" and src.get("media_type") in IMAGE_TYPES:
                    images.append(f"data:{src['media_type']};base64,{src.get('data', '')}")
            elif bt == "tool_reference":
                texts.append(f"[已加载工具] {b.get('tool_name', '')}")
    return {"text": "\n".join(texts), "images": images, "isError": bool(block.get("is_error"))}


def main_branch(entries):
    """沿 parentUuid 从最后一条消息往回走，得到当前分支；回退（rewind）掉的分支不显示。

    并行工具调用会被写成同一条 API 消息的多行，其中只有一行在链上，
    所以同一 message.id 的其他行也算进来。
    """
    by_uuid = {e["uuid"]: e for e in entries if e.get("uuid")}
    leaf = next((e for e in reversed(entries)
                 if e.get("type") in ("user", "assistant") and e.get("uuid") and not e.get("isSidechain")), None)
    on_branch, cur = set(), leaf
    while cur and cur["uuid"] not in on_branch:
        on_branch.add(cur["uuid"])
        cur = by_uuid.get(cur.get("parentUuid") or cur.get("logicalParentUuid"))
    message_ids = {e["message"].get("id") for e in entries
                   if e.get("type") == "assistant" and e.get("uuid") in on_branch}
    message_ids.discard(None)
    return [e for e in entries
            if e.get("uuid") in on_branch
            or (e.get("type") == "assistant" and not e.get("isSidechain")
                and e.get("message", {}).get("id") in message_ids)]


def attachment_text(entry):
    rendered = entry.get("rendered")
    if isinstance(rendered, list):
        text = "\n\n".join(r.get("content", "") for r in rendered if isinstance(r, dict))
        if text.strip():
            return text
    return None


def load_session(source, path):
    entries = read_entries(path)
    results = {}
    for e in entries:
        if e.get("type") == "user":
            content = e.get("message", {}).get("content")
            if isinstance(content, list):
                for b in content:
                    if b.get("type") == "tool_result":
                        results[b.get("tool_use_id")] = result_payload(b)

    items, group = [], None

    def close():
        nonlocal group
        if group and group["blocks"]:
            items.append(group)
        group = None

    for e in main_branch(entries):
        t = e.get("type")
        ts = e.get("timestamp")
        if t == "assistant":
            if group is None:
                # 会话中途可能换过目录，回复里的相对路径按当时的工作目录解析
                group = {"kind": "assistant", "ts": ts, "model": e["message"].get("model"),
                         "cwd": e.get("cwd"), "blocks": []}
            for b in e["message"].get("content") or []:
                bt = b.get("type")
                if bt == "text" and b.get("text", "").strip():
                    group["blocks"].append({"type": "text", "text": b["text"]})
                elif bt in ("thinking", "redacted_thinking"):
                    group["blocks"].append({"type": "thinking", "text": b.get("thinking", ""),
                                            "ms": e.get("thinkingDurationMs")})
                elif bt in ("tool_use", "server_tool_use"):
                    group["blocks"].append({"type": "tool", "id": b.get("id"), "name": b.get("name", ""),
                                            "input": b.get("input", {}), "result": results.get(b.get("id"))})
        elif t == "user":
            if e.get("isCompactSummary"):
                close()
                items.append({"kind": "compact", "ts": ts, "text": user_text({**e, "isCompactSummary": False})})
                continue
            content = e.get("message", {}).get("content")
            raw = content if isinstance(content, str) else "\n\n".join(
                b.get("text", "") for b in content or [] if b.get("type") == "text")
            stdout = STDOUT_RE.search(raw or "")
            if stdout:
                close()
                items.append({"kind": "system", "ts": ts, "label": "命令输出", "text": stdout.group(2).strip()})
                continue
            text = user_text(e)
            images = []
            if isinstance(content, list):
                for b in content:
                    src = b.get("source", {}) if b.get("type") == "image" else {}
                    if src.get("type") == "base64" and src.get("media_type") in IMAGE_TYPES:
                        images.append(f"data:{src['media_type']};base64,{src.get('data', '')}")
            reminders = REMINDER_RE.findall(raw or "")
            if text or images:
                close()
                if reminders:
                    items.append({"kind": "system", "ts": ts, "label": "注入的上下文", "text": "\n\n".join(reminders)})
                items.append({"kind": "user", "ts": ts, "text": text, "images": images})
            elif e.get("isMeta") and raw.strip():
                target = group["blocks"] if group else items
                block = {"kind": "system", "type": "system", "ts": ts, "label": "元消息", "text": raw.strip()}
                target.append(block)
        elif t == "attachment":
            text = attachment_text(e)
            if text:
                label = (e.get("attachment") or {}).get("type") or "附件"
                block = {"kind": "system", "type": "system", "ts": ts, "label": label, "text": text}
                (group["blocks"] if group else items).append(block)
    close()

    summary = summarize(path)
    desktop = load_desktop_index(source).get(path.stem, {})
    return {
        "id": path.stem,
        "title": desktop.get("title") or summary["title"] or summary["firstPrompt"][:60] or "（无标题）",
        "cwd": summary["cwd"],
        "start": summary["start"],
        "end": summary["end"],
        "model": summary["model"],
        "accounts": desktop.get("accounts", []),
        "path": str(path),
        "items": items,
    }


def resolve_session(source, project, sid):
    if not project or not sid or not SESSION_ID_RE.match(sid):
        return None
    if project in (".", "..") or Path(project).name != project or (source.projects / project).is_symlink():
        return None
    path = source.projects / project / f"{sid}.jsonl"
    return path if not path.is_symlink() and path.is_file() else None


class Handler(BaseHTTPRequestHandler):
    server_version = "SessionViewer/1.0"

    def log_message(self, fmt, *args):
        pass

    def send(self, status, body, ctype):
        data = body if isinstance(body, bytes) else body.encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Content-Security-Policy", CSP)
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Referrer-Policy", "no-referrer")
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def send_json(self, obj, status=200):
        self.send(status, json.dumps(obj, ensure_ascii=False), "application/json; charset=utf-8")

    def do_GET(self):
        # 只接受通过本机地址访问，防止 DNS 重绑定让外部网页读取会话
        host = (self.headers.get("Host") or "").rsplit(":", 1)[0]
        if host not in ("127.0.0.1", "localhost"):
            return self.send(403, "forbidden", "text/plain; charset=utf-8")
        url = urlparse(self.path)
        if url.path in STATIC_FILES:
            name, ctype = STATIC_FILES[url.path]
            return self.send(200, (STATIC / name).read_bytes(), ctype)
        if url.path in ("/api/sessions", "/api/session"):
            q = parse_qs(url.query, keep_blank_values=True)
            source = SOURCES.get(q.get("source", ["official"])[0])
            if source is None:
                return self.send_json({"error": "未知数据源"}, 400)
            try:
                if url.path == "/api/sessions":
                    exists = source.projects.is_dir()
                    return self.send_json({"sessions": list_sessions(source) if exists else [],
                                           "exists": exists, "projectsDir": str(source.projects)})
                path = resolve_session(source, q.get("project", [""])[0], q.get("id", [""])[0])
                if not path:
                    return self.send_json({"error": "找不到这个会话"}, 404)
                return self.send_json(load_session(source, path))
            except OSError:
                return self.send_json({"error": "无法读取会话，请检查目录和访问权限"}, 500)
        self.send(404, "not found", "text/plain; charset=utf-8")


def main():
    parser = argparse.ArgumentParser(description="本地只读的 Claude Code 会话查看器")
    parser.add_argument("--port", type=int, default=8765)
    parser.add_argument("--no-browser", action="store_true", help="启动后不自动打开浏览器")
    args = parser.parse_args()
    try:
        server = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    except OSError as err:
        sys.exit(f"端口 {args.port} 无法使用（{err.strerror}），可以用 --port 换一个端口。")
    url = f"http://127.0.0.1:{args.port}/"
    print(f"会话查看器已启动：{url}\n官方目录：{SOURCES['official'].projects}\n本地备份：{SOURCES['backup'].projects}\n按 Ctrl+C 退出。")
    if not args.no_browser:
        threading.Timer(0.5, webbrowser.open, [url]).start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\n已退出。")


if __name__ == "__main__":
    main()
