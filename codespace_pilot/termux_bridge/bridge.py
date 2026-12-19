#!/usr/bin/env python3
"""Minimal zero-dependency WebSocket + PTY bridge for Termux -> GitHub Codespaces.

Runs on loopback (127.0.0.1:8765) inside Termux so the Codespace Pilot Flutter app
can list GitHub Codespaces, open a real SSH PTY session, install AI CLI agents,
and stream clean plain-text output bidirectionally.

Usage inside Termux:
    pkg install -y python openssh gh
    gh auth login
    python3 bridge.py
"""

from __future__ import annotations

import argparse
import asyncio
import base64
import fcntl
import hashlib
import json
import os
import pty
import re
import secrets
import shutil
import signal
import struct
import subprocess
import termios
from typing import Optional

WS_MAGIC = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
CODESPACE_NAME_RE = re.compile(r"^[a-zA-Z0-9._-]+$")


def build_accept_key(client_key: str) -> str:
    digest = hashlib.sha1((client_key + WS_MAGIC).encode("utf-8")).digest()
    return base64.b64encode(digest).decode("utf-8")


def encode_ws_frame(payload: bytes, opcode: int = 0x1) -> bytes:
    """Encode an unmasked server-to-client WebSocket frame."""
    header = bytearray([0x80 | (opcode & 0x0F)])
    length = len(payload)
    if length < 126:
        header.append(length)
    elif length < 65536:
        header.append(126)
        header.extend(struct.pack("!H", length))
    else:
        header.append(127)
        header.extend(struct.pack("!Q", length))
    return bytes(header) + payload


async def read_ws_frame(reader: asyncio.StreamReader) -> Optional[tuple[int, bytes]]:
    """Read a single WebSocket frame (handles fragmented continuation lightly)."""
    try:
        first_two = await reader.readexactly(2)
    except (asyncio.IncompleteReadError, ConnectionError):
        return None

    opcode = first_two[0] & 0x0F
    masked = (first_two[1] & 0x80) != 0
    length = first_two[1] & 0x7F

    if length == 126:
        ext = await reader.readexactly(2)
        length = struct.unpack("!H", ext)[0]
    elif length == 127:
        ext = await reader.readexactly(8)
        length = struct.unpack("!Q", ext)[0]

    mask_key = await reader.readexactly(4) if masked else None
    data = await reader.readexactly(length) if length else b""

    if masked and mask_key:
        data = bytes(b ^ mask_key[i % 4] for i, b in enumerate(data))

    return opcode, data


def run_cmd(args: list[str], timeout: int = 20) -> tuple[int, str, str]:
    try:
        proc = subprocess.run(
            args,
            capture_output=True,
            text=True,
            timeout=timeout,
            check=False,
        )
        return proc.returncode, proc.stdout.strip(), proc.stderr.strip()
    except FileNotFoundError:
        return 127, "", f"Command not found: {args[0]}"
    except subprocess.TimeoutExpired:
        return 124, "", f"Command timed out: {' '.join(args)}"


def check_environment() -> dict:
    has_gh = shutil.which("gh") is not None
    has_ssh = shutil.which("ssh") is not None
    gh_authed = False
    gh_user = None
    gh_error = None

    if has_gh:
        code, out, err = run_cmd(["gh", "auth", "status"], timeout=10)
        if code == 0:
            gh_authed = True
            match = re.search(r"Logged in to [^\s]+ account ([^\s]+)", out + "\n" + err)
            if match:
                gh_user = match.group(1)
        else:
            gh_error = err or out or "Not logged into GitHub CLI"

    return {
        "hasGh": has_gh,
        "hasSsh": has_ssh,
        "ghAuthed": gh_authed,
        "ghUser": gh_user,
        "ghError": gh_error,
    }


def list_codespaces() -> tuple[list[dict], Optional[str]]:
    code, out, err = run_cmd(
        [
            "gh",
            "codespace",
            "list",
            "--json",
            "name,displayName,repository,state,machineName,lastUsedAt",
        ],
        timeout=25,
    )
    if code != 0:
        return [], err or out or "Failed to list codespaces"
    try:
        items = json.loads(out or "[]")
        return items if isinstance(items, list) else [], None
    except json.JSONDecodeError as exc:
        return [], f"Invalid JSON from gh: {exc}"


class SessionClient:
    def __init__(
        self,
        reader: asyncio.StreamReader,
        writer: asyncio.StreamWriter,
        token: str,
    ) -> None:
        self.reader = reader
        self.writer = writer
        self.token = token
        self.authenticated = not bool(token)
        self.master_fd: Optional[int] = None
        self.proc: Optional[subprocess.Popen[bytes]] = None
        self.pty_task: Optional[asyncio.Task[None]] = None
        self.closed = False

    async def send_json(self, payload: dict) -> None:
        if self.closed:
            return
        raw = json.dumps(payload).encode("utf-8")
        try:
            self.writer.write(encode_ws_frame(raw, opcode=0x1))
            await self.writer.drain()
        except ConnectionError:
            self.closed = True

    def set_pty_size(self, cols: int, rows: int) -> None:
        if self.master_fd is None:
            return
        cols = max(20, min(cols, 400))
        rows = max(10, min(rows, 200))
        winsize = struct.pack("HHHH", rows, cols, 0, 0)
        try:
            fcntl.ioctl(self.master_fd, termios.TIOCSWINSZ, winsize)
        except OSError:
            pass

    async def stop_ssh(self) -> None:
        if self.pty_task and not self.pty_task.done():
            self.pty_task.cancel()
            try:
                await self.pty_task
            except asyncio.CancelledError:
                pass
        self.pty_task = None

        if self.proc and self.proc.poll() is None:
            try:
                os.killpg(os.getpgid(self.proc.pid), signal.SIGTERM)
            except (OSError, ProcessLookupError):
                pass
            try:
                self.proc.wait(timeout=2)
            except subprocess.TimeoutExpired:
                try:
                    os.killpg(os.getpgid(self.proc.pid), signal.SIGKILL)
                except (OSError, ProcessLookupError):
                    pass
        self.proc = None

        if self.master_fd is not None:
            try:
                os.close(self.master_fd)
            except OSError:
                pass
            self.master_fd = None

    async def start_ssh(self, codespace: str, cols: int = 80, rows: int = 28) -> None:
        if not CODESPACE_NAME_RE.match(codespace):
            await self.send_json({"type": "error", "message": "Invalid codespace name."})
            return

        await self.stop_ssh()
        await self.send_json(
            {"type": "status", "stage": "opening", "message": f"Opening SSH tunnel to {codespace}..."}
        )

        master_fd, slave_fd = pty.openpty()
        self.master_fd = master_fd
        self.set_pty_size(cols, rows)

        env = os.environ.copy()
        env.setdefault("TERM", "xterm-256color")

        try:
            self.proc = subprocess.Popen(
                ["gh", "codespace", "ssh", "-c", codespace],
                stdin=slave_fd,
                stdout=slave_fd,
                stderr=slave_fd,
                env=env,
                start_new_session=True,
                close_fds=True,
            )
        except OSError as exc:
            os.close(slave_fd)
            await self.stop_ssh()
            await self.send_json({"type": "error", "message": f"Failed to launch ssh: {exc}"})
            return
        finally:
            try:
                os.close(slave_fd)
            except OSError:
                pass

        await self.send_json(
            {"type": "status", "stage": "connected", "codespace": codespace, "message": "SSH session attached."}
        )
        self.pty_task = asyncio.create_task(self._pump_pty())

    async def _pump_pty(self) -> None:
        loop = asyncio.get_running_loop()
        fd = self.master_fd
        if fd is None:
            return
        try:
            while not self.closed:
                data = await loop.run_in_executor(None, self._read_chunk, fd)
                if not data:
                    break
                text = data.decode("utf-8", errors="replace")
                await self.send_json({"type": "output", "data": text})
        except asyncio.CancelledError:
            raise
        finally:
            code = self.proc.poll() if self.proc else None
            await self.send_json(
                {"type": "status", "stage": "disconnected", "message": f"SSH session ended (code {code})."}
            )

    @staticmethod
    def _read_chunk(fd: int) -> bytes:
        try:
            return os.read(fd, 4096)
        except OSError:
            return b""

    async def handle_message(self, raw_text: str) -> None:
        try:
            msg = json.loads(raw_text)
        except json.JSONDecodeError:
            await self.send_json({"type": "error", "message": "Invalid JSON message."})
            return

        msg_type = msg.get("type")
        if msg_type == "auth":
            supplied = str(msg.get("token", ""))
            if not self.token or secrets.compare_digest(supplied, self.token):
                self.authenticated = True
                await self.send_json({"type": "auth_ok"})
            else:
                await self.send_json({"type": "error", "message": "Invalid bridge token."})
            return

        if not self.authenticated:
            await self.send_json({"type": "error", "message": "Authentication required."})
            return

        if msg_type == "check_env":
            env_info = await asyncio.get_running_loop().run_in_executor(None, check_environment)
            await self.send_json({"type": "env", **env_info})
        elif msg_type == "list_codespaces":
            items, err = await asyncio.get_running_loop().run_in_executor(None, list_codespaces)
            await self.send_json({"type": "codespaces", "items": items, "error": err})
        elif msg_type == "ssh_connect":
            codespace = str(msg.get("codespace", "")).strip()
            cols = int(msg.get("cols", 80))
            rows = int(msg.get("rows", 28))
            await self.start_ssh(codespace, cols=cols, rows=rows)
        elif msg_type == "send_input":
            data = str(msg.get("data", ""))
            if self.master_fd is None:
                await self.send_json({"type": "error", "message": "No active SSH session."})
                return
            try:
                os.write(self.master_fd, data.encode("utf-8"))
            except OSError as exc:
                await self.send_json({"type": "error", "message": f"Write failed: {exc}"})
        elif msg_type == "resize":
            self.set_pty_size(int(msg.get("cols", 80)), int(msg.get("rows", 28)))
        elif msg_type == "disconnect":
            await self.stop_ssh()
        elif msg_type == "ping":
            await self.send_json({"type": "pong"})
        else:
            await self.send_json({"type": "error", "message": f"Unknown message type: {msg_type}"})

    async def serve(self) -> None:
        try:
            header_bytes = await self.reader.readuntil(b"\r\n\r\n")
        except (asyncio.IncompleteReadError, asyncio.LimitOverrunError, ConnectionError):
            self.writer.close()
            return

        headers: dict[str, str] = {}
        for line in header_bytes.decode("latin-1").split("\r\n")[1:]:
            if ":" in line:
                key, value = line.split(":", 1)
                headers[key.strip().lower()] = value.strip()

        ws_key = headers.get("sec-websocket-key")
        if not ws_key:
            self.writer.write(b"HTTP/1.1 400 Bad Request\r\n\r\nWebSocket required")
            await self.writer.drain()
            self.writer.close()
            return

        accept = build_accept_key(ws_key)
        response = (
            "HTTP/1.1 101 Switching Protocols\r\n"
            "Upgrade: websocket\r\n"
            "Connection: Upgrade\r\n"
            f"Sec-WebSocket-Accept: {accept}\r\n\r\n"
        )
        self.writer.write(response.encode("latin-1"))
        await self.writer.drain()

        await self.send_json(
            {"type": "hello", "authRequired": bool(self.token), "version": "1.0.0"}
        )

        try:
            while not self.closed:
                frame = await read_ws_frame(self.reader)
                if frame is None:
                    break
                opcode, payload = frame
                if opcode == 0x8:  # Close
                    break
                if opcode == 0x9:  # Ping
                    self.writer.write(encode_ws_frame(payload, opcode=0xA))
                    await self.writer.drain()
                    continue
                if opcode == 0x1:  # Text
                    await self.handle_message(payload.decode("utf-8", errors="replace"))
        finally:
            self.closed = True
            await self.stop_ssh()
            self.writer.close()
            try:
                await self.writer.wait_closed()
            except ConnectionError:
                pass


async def run_server(host: str, port: int, token: str) -> None:
    async def handle_client(reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
        client = SessionClient(reader, writer, token=token)
        await client.serve()

    server = await asyncio.start_server(handle_client, host, port)
    print(f"Codespace Pilot Termux bridge listening on ws://{host}:{port}")
    if token:
        print(f"Auth token enabled (length {len(token)}).")
    else:
        print("Auth token disabled (loopback-only mode).")
    async with server:
        await server.serve_forever()


def main() -> None:
    parser = argparse.ArgumentParser(description="Termux WebSocket PTY bridge for Codespace Pilot.")
    parser.add_argument("--host", default="127.0.0.1", help="Bind host (default: 127.0.0.1)")
    parser.add_argument("--port", type=int, default=8765, help="Bind port (default: 8765)")
    parser.add_argument(
        "--token",
        default=os.environ.get("BRIDGE_TOKEN", ""),
        help="Optional shared secret token (or set BRIDGE_TOKEN).",
    )
    args = parser.parse_args()
    try:
        asyncio.run(run_server(args.host, args.port, args.token))
    except KeyboardInterrupt:
        print("\nBridge stopped.")


if __name__ == "__main__":
    main()
