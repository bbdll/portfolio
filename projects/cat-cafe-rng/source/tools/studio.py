#!/usr/bin/env python3
"""Roblox Studio'nun yerleşik MCP sunucusuna (StudioMCP) doğrudan bağlanan küçük istemci.

Not: Studio'nun bağlanabilmesi için bir StudioMCP süreci sürekli açık olmalı (host). Bu istemci
her çağrıda kısa ömürlü bir StudioMCP başlatır; host zaten çalışıyorsa proxy olarak ona bağlanır.

Kullanım:
  studio.py --list [-v]                     # araçları listele (-v: şemalarla)
  studio.py <araç> '<json argümanlar>'       # bir aracı çağır
  studio.py <araç> @dosya.json               # argümanları dosyadan oku
  "studio_id" verilmezse bağlı ilk Studio kullanılır.
Seçenekler:
  --timeout N    yanıt için en fazla N saniye bekle (varsayılan 180)
  --image-dir D  araç görüntü döndürürse PNG olarak buraya kaydet
"""
import base64
import json
import os
import queue
import subprocess
import sys
import threading
import time

STUDIO_MCP = "/Applications/RobloxStudio.app/Contents/MacOS/StudioMCP"


class StudioClient:
    def __init__(self) -> None:
        self.proc = subprocess.Popen(
            [STUDIO_MCP], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, bufsize=1
        )
        self.lines: "queue.Queue[str]" = queue.Queue()
        threading.Thread(target=lambda: [self.lines.put(l) for l in self.proc.stdout], daemon=True).start()
        self.next_id = 1
        self._request("initialize", {
            "protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "uk-studio", "version": "1"}}, 30)
        self._send({"jsonrpc": "2.0", "method": "notifications/initialized"})
        self._studio_id = None

    def _send(self, message: dict) -> None:
        self.proc.stdin.write(json.dumps(message) + "\n")
        self.proc.stdin.flush()

    def _request(self, method: str, params: dict, timeout: float) -> dict:
        request_id = self.next_id
        self.next_id += 1
        self._send({"jsonrpc": "2.0", "id": request_id, "method": method, "params": params})
        deadline = time.time() + timeout
        while time.time() < deadline:
            try:
                line = self.lines.get(timeout=max(0.1, deadline - time.time()))
            except queue.Empty:
                break
            try:
                message = json.loads(line)
            except json.JSONDecodeError:
                continue
            if message.get("id") == request_id:
                if "error" in message:
                    raise RuntimeError(json.dumps(message["error"], ensure_ascii=False))
                return message["result"]
        raise TimeoutError(f"{method}: {timeout:.0f} sn içinde yanıt gelmedi")

    def list_tools(self) -> list:
        return self._request("tools/list", {}, 60)["tools"]

    def studio_id(self) -> str:
        if self._studio_id is None:
            studios = json.loads(self.call_raw("list_roblox_studios", {})["content"][0]["text"])["studios"]
            if not studios:
                raise RuntimeError("Bağlı Studio yok (Studio'da 'Enable Studio as MCP server' açık mı, host çalışıyor mu?)")
            self._studio_id = studios[0]["id"]
        return self._studio_id

    def call_raw(self, name: str, arguments: dict, timeout: float = 180) -> dict:
        return self._request("tools/call", {"name": name, "arguments": arguments}, timeout)

    def call(self, name: str, arguments: dict, timeout: float = 180) -> dict:
        if name != "list_roblox_studios" and "studio_id" not in arguments:
            arguments = {**arguments, "studio_id": self.studio_id()}
        return self.call_raw(name, arguments, timeout)

    def text(self, name: str, arguments: dict, timeout: float = 180) -> str:
        result = self.call(name, arguments, timeout)
        parts = [item["text"] for item in result.get("content", []) if item.get("type") == "text"]
        output = "\n".join(parts)
        if result.get("isError"):
            raise RuntimeError(output)
        return output

    def close(self) -> None:
        self.proc.terminate()


def main() -> int:
    args = sys.argv[1:]
    timeout = 180.0
    image_dir = None
    if "--timeout" in args:
        i = args.index("--timeout")
        timeout = float(args[i + 1])
        del args[i : i + 2]
    if "--image-dir" in args:
        i = args.index("--image-dir")
        image_dir = args[i + 1]
        del args[i : i + 2]
    if not args:
        print(__doc__)
        return 2

    client = StudioClient()
    try:
        if args[0] == "--list":
            for tool in client.list_tools():
                print(f"- {tool['name']}: {(tool.get('description') or '').splitlines()[0][:150]}")
                if "-v" in args:
                    print("  şema:", json.dumps(tool.get("inputSchema"), ensure_ascii=False))
            return 0

        name = args[0]
        raw = args[1] if len(args) > 1 else "{}"
        if raw.startswith("@"):
            with open(raw[1:], encoding="utf-8") as handle:
                raw = handle.read()
        result = client.call(name, json.loads(raw), timeout)
        for index, item in enumerate(result.get("content", [])):
            if item.get("type") == "text":
                print(item["text"])
            elif item.get("type") == "image":
                target_dir = image_dir or "."
                os.makedirs(target_dir, exist_ok=True)
                path = os.path.join(target_dir, f"{name}_{int(time.time())}_{index}.png")
                with open(path, "wb") as handle:
                    handle.write(base64.b64decode(item["data"]))
                print("GÖRÜNTÜ:", path)
        return 1 if result.get("isError") else 0
    finally:
        client.close()


if __name__ == "__main__":
    sys.exit(main())
