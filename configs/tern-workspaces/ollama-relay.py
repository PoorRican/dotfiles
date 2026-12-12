"""Allow one Ollama model over a private Unix socket for a reverse SSH forward.

Only POST /v1/chat/completions is served. The relay rebuilds the request from
approved text and function-tool fields. No caller headers are forwarded, no
redirect is followed, and the upstream is always on loopback. This is not an
authentication layer or a spend limit; any user able to reach the remote
loopback port can use the granted model.
"""

import argparse
import http.client
import json
import os
import re
import socketserver
import threading
from http.server import BaseHTTPRequestHandler


PATH = "/v1/chat/completions"
MAX_BODY, MAX_ITEMS = 512 * 1024, 128
NAME = re.compile(r"[A-Za-z0-9_.:-]{1,128}")


def unique(pairs):
    if len({key for key, _ in pairs}) != len(pairs):
        raise ValueError("duplicate JSON key")
    return dict(pairs)


def text(content):
    """Return the text, or reject images, files and audio."""
    if isinstance(content, list):
        ok = all(isinstance(p, dict) and p.get("type") == "text" and isinstance(p.get("text"), str) for p in content)
        return "".join(p["text"] for p in content) if ok else None
    return content if isinstance(content, str) else None


def name(value):
    if not isinstance(value, str) or not NAME.fullmatch(value):
        raise ValueError("invalid function name")
    return value


def ident(value):
    if not isinstance(value, str) or not 0 < len(value) <= 128:
        raise ValueError("invalid tool call id")
    return value


def call(item):
    fn = item.get("function") if isinstance(item, dict) else None
    if not isinstance(fn, dict) or item.get("type", "function") != "function" or not isinstance(fn.get("arguments"), str):
        raise ValueError("invalid assistant tool call")
    return {"id": ident(item.get("id")), "type": "function", "function": {"name": name(fn.get("name")), "arguments": fn["arguments"]}}


def declaration(item):
    fn = item.get("function") if isinstance(item, dict) and item.get("type") == "function" else None
    if not isinstance(fn, dict) or not isinstance(fn.get("parameters", {}), dict) or not isinstance(fn.get("description", ""), str):
        raise ValueError("tools must be function declarations")
    return {"type": "function", "function": {"name": name(fn.get("name")), **{k: fn[k] for k in ("description", "parameters") if k in fn}}}


def message(msg):
    if not isinstance(msg, dict):
        raise ValueError("each message must be an object")
    role = msg.get("role")
    body = "" if role == "assistant" and msg.get("content") is None else text(msg.get("content"))
    if role not in ("system", "user", "assistant", "tool") or body is None:
        raise ValueError("messages must be system/user/assistant/tool text")
    out = {"role": role, "content": body}
    if role == "tool":
        out["tool_call_id"] = ident(msg.get("tool_call_id"))
    calls = msg.get("tool_calls") if role == "assistant" else None
    if calls:
        if not isinstance(calls, list) or len(calls) > MAX_ITEMS:
            raise ValueError("invalid assistant tool calls")
        out["tool_calls"] = [call(c) for c in calls]
    return out


def build(req, model, upstream_model, max_tokens):
    """Rebuild a request from approved fields; ValueError carries the refusal reason."""
    if not isinstance(req, dict) or req.get("model") != model:
        raise ValueError(f"only model {model} is permitted")
    messages, tools = req.get("messages"), req.get("tools")
    if not isinstance(messages, list) or not 0 < len(messages) <= 4 * MAX_ITEMS:
        raise ValueError("messages must be a non-empty list")
    out = {"model": upstream_model, "messages": [message(m) for m in messages], "stream": req.get("stream") is True}
    if tools:
        if not isinstance(tools, list) or len(tools) > MAX_ITEMS:
            raise ValueError(f"tools must be a list of at most {MAX_ITEMS} function declarations")
        out["tools"] = [declaration(t) for t in tools]
    choice = req.get("tool_choice")
    if isinstance(choice, dict):
        if choice.get("type") != "function" or not isinstance(choice.get("function"), dict):
            raise ValueError("invalid function choice")
        choice = {"type": "function", "function": {"name": name(choice["function"].get("name"))}}
    if choice is not None:
        if choice not in ("none", "auto", "required") and not isinstance(choice, dict):
            raise ValueError("invalid tool_choice")
        out["tool_choice"] = choice
    tokens = req.get("max_tokens", req.get("max_completion_tokens", max_tokens))
    if type(tokens) is not int or not 0 < tokens <= max_tokens:
        raise ValueError(f"max_tokens must be 1..{max_tokens}")
    out["max_tokens"] = tokens
    for key, high in (("temperature", 2), ("top_p", 1)):
        if key in req:
            if isinstance(req[key], bool) or not isinstance(req[key], (int, float)) or not 0 <= req[key] <= high:
                raise ValueError(f"{key} must be 0..{high}")
            out[key] = req[key]
    if out["stream"] and isinstance(req.get("stream_options"), dict) and req["stream_options"].get("include_usage") is True:
        out["stream_options"] = {"include_usage": True}
    return out


class Handler(BaseHTTPRequestHandler):
    protocol_version, timeout = "HTTP/1.1", 30

    def log_message(self, *args):
        pass

    def reply(self, code, message):
        body = json.dumps({"error": {"message": message, "type": "relay_refused"}}).encode()
        self.close_connection = True
        self.send_response(code)
        for key, value in (("Content-Type", "application/json"), ("Content-Length", str(len(body))), ("Connection", "close")):
            self.send_header(key, value)
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def send_error(self, code, message=None, explain=None):
        self.reply(code, message or "refused")

    do_GET = do_HEAD = do_PUT = do_PATCH = do_DELETE = do_OPTIONS = lambda self: self.reply(405, "POST only")

    def do_POST(self):
        length = self.headers.get_all("Content-Length") or []
        if self.path != PATH:
            return self.reply(404, f"only POST {PATH} is served")
        if self.headers.get("Transfer-Encoding") or len(length) != 1 or not (length[0].isascii() and length[0].isdigit()):
            return self.reply(411, "exactly one numeric Content-Length is required")
        try:
            size = int(length[0])
        except ValueError:
            size = 0
        if self.headers.get_content_type() != "application/json" or not 0 < size <= MAX_BODY:
            return self.reply(415, f"application/json body of 1..{MAX_BODY} bytes required")
        config = self.server.config
        try:
            payload = json.loads(self.rfile.read(size), object_pairs_hook=unique)
            body = build(payload, config.model, config.upstream_model, config.max_tokens)
        except (ValueError, RecursionError) as exc:
            return self.reply(400, str(exc))
        conn = http.client.HTTPConnection("127.0.0.1", config.upstream_port, timeout=300)
        try:
            try:
                conn.request("POST", PATH, json.dumps(body), {"Content-Type": "application/json"})
                resp = conn.getresponse()
            except (OSError, http.client.HTTPException):
                return self.reply(502, "local Ollama is unreachable")
            if resp.status != 200:  # Includes redirects, which are never followed.
                return self.reply(502, f"Ollama answered HTTP {resp.status}")
            self.close_connection = True
            self.send_response(200)
            self.send_header("Content-Type", "text/event-stream" if body["stream"] else "application/json")
            self.send_header("Connection", "close")
            self.end_headers()
            while chunk := resp.read1(8192):
                self.wfile.write(chunk)
        except (OSError, http.client.HTTPException):
            pass  # Either side dropped the stream; closing the connection ends it.
        finally:
            conn.close()


class Server(socketserver.ThreadingMixIn, socketserver.UnixStreamServer):
    daemon_threads = True

    def __init__(self, config):
        self.config = config
        self.slots = threading.BoundedSemaphore(2)
        super().__init__(config.socket, Handler)

    def process_request(self, request, address):
        # Apply backpressure before starting threads or accepting request bodies.
        self.slots.acquire()
        try:
            super().process_request(request, address)
        except BaseException:
            self.slots.release()
            raise

    def process_request_thread(self, request, address):
        try:
            super().process_request_thread(request, address)
        finally:
            self.slots.release()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("socket", help="Unix socket inside a private runtime directory")
    parser.add_argument("--model", required=True, help="only model identifier accepted from the workspace")
    parser.add_argument("--upstream-model", required=True, help="model identifier sent to local Ollama")
    parser.add_argument("--upstream-port", type=int, required=True, help="Ollama TCP port on loopback")
    parser.add_argument("--max-tokens", type=int, required=True, help="maximum permitted output tokens per request")
    os.umask(0o077)
    with Server(parser.parse_args()) as server:
        server.serve_forever()


if __name__ == "__main__":
    main()
