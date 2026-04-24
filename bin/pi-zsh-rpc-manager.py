#!/usr/bin/env python3
import argparse
import json
import os
import socket
import subprocess
import threading
import time
import signal
from contextlib import suppress
from pathlib import Path


def shell_prompt_from_request(req: dict) -> str:
    cwd = req.get("cwd") or os.getcwd()
    prompt = (req.get("prompt") or "").strip()
    history = req.get("history") or []
    if not isinstance(history, list):
        history = [str(history)]
    transcript_blocks = req.get("transcript_blocks") or []
    if not isinstance(transcript_blocks, list):
        transcript_blocks = []

    transcript_text = []
    for idx, block in enumerate(transcript_blocks[-3:], start=1):
        if not isinstance(block, dict):
            continue
        transcript_text.append(f"Block {idx} command: {block.get('command', '')}")
        transcript_text.append(f"Block {idx} output:\n{block.get('output', '')}")

    return f"""You are helping from inside a zsh shell integration.
Your job is to suggest the next shell action.
Return exactly one JSON object and nothing else.
Schema:
{{
  "action": "suggest" | "ask" | "noop",
  "command": "string",
  "explanation": "string",
  "risk": "low" | "medium" | "high",
  "question": "string"
}}
Rules:
- Prefer a single shell command when action=suggest.
- Keep explanations short and practical.
- Use action=ask when the request is ambiguous or risky.
- Use the recent transcript blocks as the primary context for prompts like "fix error above".
- Do not use markdown fences.
- Do not include prose outside the JSON object.
- If you are not confident, ask a short clarifying question instead of guessing.

Current cwd: {cwd}
Recent shell history:
{chr(10).join("- " + str(item) for item in history[-20:])}

Recent terminal transcript blocks:
{chr(10).join(transcript_text)}

User request: {prompt}
"""


class RpcPiSession:
    def __init__(self, pi_bin: str, cwd: str, runtime_dir: Path, debug: bool = False):
        self.pi_bin = pi_bin
        self.cwd = cwd
        self.runtime_dir = runtime_dir
        self.debug = debug
        self.proc = None
        self.lock = threading.Lock()
        self.req_counter = 0
        self.log_path = runtime_dir / "rpc-manager.log"

    def log(self, msg: str):
        if not self.debug:
            return
        with self.log_path.open("a", encoding="utf-8") as f:
            f.write(msg + "\n")

    def start(self):
        self.runtime_dir.mkdir(parents=True, exist_ok=True)
        self.proc = subprocess.Popen(
            [self.pi_bin, "--mode", "rpc", "--no-session"],
            cwd=self.cwd,
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            bufsize=1,
        )
        self.log(f"started pi rpc pid={self.proc.pid}")
        threading.Thread(target=self._drain_stderr, daemon=True).start()

    def _drain_stderr(self):
        assert self.proc and self.proc.stderr
        for line in self.proc.stderr:
            self.log(f"stderr: {line.rstrip()}")

    def next_id(self) -> str:
        self.req_counter += 1
        return f"req-{self.req_counter}"

    def prompt(self, req: dict, timeout: int = 90) -> dict:
        if not self.proc or self.proc.poll() is not None:
            raise RuntimeError("pi rpc process is not running")
        assert self.proc.stdin and self.proc.stdout

        with self.lock:
            prompt_text = shell_prompt_from_request(req)
            req_id = self.next_id()
            cmd = {"id": req_id, "type": "prompt", "message": prompt_text}
            self.proc.stdin.write(json.dumps(cmd) + "\n")
            self.proc.stdin.flush()
            self.log(f"sent prompt id={req_id}")

            response_ok = False
            assistant_text = None
            deadline = time.time() + timeout

            while time.time() < deadline:
                line = self.proc.stdout.readline()
                if not line:
                    if self.proc.poll() is not None:
                        raise RuntimeError("pi rpc process exited unexpectedly")
                    time.sleep(0.05)
                    continue
                line = line.rstrip("\r\n")
                self.log(f"stdout: {line}")
                try:
                    evt = json.loads(line)
                except Exception:
                    continue

                if evt.get("type") == "response" and evt.get("id") == req_id:
                    if not evt.get("success"):
                        return {
                            "ok": False,
                            "version": 1,
                            "session_id": req.get("session_id", "unknown"),
                            "error": f"rpc prompt rejected: {evt}",
                            "source": "pi-rpc",
                        }
                    response_ok = True
                    continue

                if not response_ok:
                    continue

                if evt.get("type") == "message_end":
                    message = evt.get("message") or {}
                    if message.get("role") != "assistant":
                        continue
                    content = message.get("content") or []
                    parts = []
                    for item in content:
                        if isinstance(item, dict) and item.get("type") == "text":
                            parts.append(item.get("text", ""))
                    if parts:
                        assistant_text = "".join(parts).strip()
                        break

            if assistant_text is None:
                return {
                    "ok": False,
                    "version": 1,
                    "session_id": req.get("session_id", "unknown"),
                    "error": "timed out waiting for rpc assistant response",
                    "source": "pi-rpc",
                }

            try:
                payload = json.loads(assistant_text)
            except Exception:
                return {
                    "ok": False,
                    "version": 1,
                    "session_id": req.get("session_id", "unknown"),
                    "error": f"assistant returned non-json text: {assistant_text[:300]}",
                    "source": "pi-rpc",
                }

            return {
                "ok": True,
                "version": 1,
                "session_id": req.get("session_id", "unknown"),
                "action": payload.get("action", "suggest"),
                "command": payload.get("command", ""),
                "explanation": payload.get("explanation", ""),
                "risk": payload.get("risk", "medium"),
                "question": payload.get("question", ""),
                "source": "pi-rpc",
            }

    def stop(self):
        if self.proc and self.proc.poll() is None:
            self.proc.terminate()
            try:
                self.proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                self.proc.kill()
        self.log("stopped pi rpc")


class Server:
    def __init__(
        self,
        socket_path: Path,
        pi_bin: str,
        cwd: str,
        runtime_dir: Path,
        debug: bool = False,
    ):
        self.socket_path = socket_path
        self.session = RpcPiSession(
            pi_bin=pi_bin, cwd=cwd, runtime_dir=runtime_dir, debug=debug
        )
        self.debug = debug
        self.runtime_dir = runtime_dir

    def serve(self):
        self.runtime_dir.mkdir(parents=True, exist_ok=True)
        if self.socket_path.exists():
            self.socket_path.unlink()
        
        def handle_signal(signum, frame):
            self.session.log(f"received signal {signum}, stopping")
            raise SystemExit(0)
            
        signal.signal(signal.SIGTERM, handle_signal)
        signal.signal(signal.SIGINT, handle_signal)

        self.session.start()
        server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        server.bind(str(self.socket_path))
        server.listen(5)
        try:
            while True:
                conn, _ = server.accept()
                with conn:
                    data = b""
                    while True:
                        chunk = conn.recv(65536)
                        if not chunk:
                            break
                        data += chunk
                    if not data:
                        continue
                    try:
                        req = json.loads(data.decode("utf-8"))
                    except Exception as e:
                        conn.sendall(
                            json.dumps(
                                {"ok": False, "error": str(e), "source": "pi-rpc"}
                            ).encode("utf-8")
                        )
                        continue
                    action = req.get("manager_action", "prompt")
                    if action == "stop":
                        self.session.stop()
                        conn.sendall(
                            json.dumps(
                                {"ok": True, "stopped": True, "source": "pi-rpc"}
                            ).encode("utf-8")
                        )
                        break
                    elif action == "status":
                        conn.sendall(
                            json.dumps(
                                {
                                    "ok": True,
                                    "running": self.session.proc
                                    and self.session.proc.poll() is None,
                                    "source": "pi-rpc",
                                }
                            ).encode("utf-8")
                        )
                    else:
                        resp = self.session.prompt(req)
                        conn.sendall(json.dumps(resp).encode("utf-8"))
        finally:
            self.session.stop()
            with suppress(FileNotFoundError):
                self.socket_path.unlink()


def send(socket_path: Path, payload: dict) -> dict:
    sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    sock.connect(str(socket_path))
    sock.sendall(json.dumps(payload).encode("utf-8"))
    sock.shutdown(socket.SHUT_WR)
    chunks = []
    while True:
        chunk = sock.recv(65536)
        if not chunk:
            break
        chunks.append(chunk)
    sock.close()
    return json.loads(b"".join(chunks).decode("utf-8"))


def main():
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="cmd", required=True)

    serve_p = sub.add_parser("serve")
    serve_p.add_argument("--socket", required=True)
    serve_p.add_argument("--pi-bin", required=True)
    serve_p.add_argument("--cwd", required=True)
    serve_p.add_argument("--runtime-dir", required=True)
    serve_p.add_argument("--debug", action="store_true")

    send_p = sub.add_parser("send")
    send_p.add_argument("--socket", required=True)
    send_p.add_argument("--payload", required=True)

    args = parser.parse_args()
    if args.cmd == "serve":
        Server(
            Path(args.socket),
            args.pi_bin,
            args.cwd,
            Path(args.runtime_dir),
            debug=args.debug,
        ).serve()
    else:
        payload = json.loads(args.payload)
        print(json.dumps(send(Path(args.socket), payload)))


if __name__ == "__main__":
    main()
