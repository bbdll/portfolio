#!/usr/bin/env python3
"""Proje kaynaklarını açık Studio'ya yükler (Rojo'nun default.project.json düzeniyle aynı) ve
isteğe bağlı olarak birim testleri Studio içinde çalıştırır.

Kullanım:
  sync_to_studio.py            # src/ -> Studio (Shared, Server, Client klasörleri yeniden kurulur)
  sync_to_studio.py --no-devchecks   # aynısı, ama Studio kontrol betiği kapalı (kalıcılık testi için)
  sync_to_studio.py --test     # tests/ -> ServerStorage.Testler, çalıştır, sonucu yazdır, klasörü sil
Eşleme:
  src/shared  -> ReplicatedStorage.Shared                         (.luau = ModuleScript, saf mantık)
  src/visual  -> ReplicatedStorage.Visual                         (.luau = ModuleScript, istemci görselleri)
  src/server  -> ServerScriptService.Server                       (.server.luau = Script)
  src/client  -> StarterPlayer.StarterPlayerScripts.Client        (.client.luau = LocalScript)
"""
import os
import re
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from studio import StudioClient  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

MAPPING = [
    ("src/shared", 'game:GetService("ReplicatedStorage")', "Shared"),
    ("src/visual", 'game:GetService("ReplicatedStorage")', "Visual"),
    ("src/server", 'game:GetService("ServerScriptService")', "Server"),
    ("src/client", 'game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")', "Client"),
    ("src/first", 'game:GetService("ReplicatedFirst")', "First"),
]

PRELUDE = """
local function folder(parent, name)
	local old = parent:FindFirstChild(name)
	if old then old:Destroy() end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end
local function make(parent, className, name, source)
	local s = Instance.new(className)
	s.Name = name
	s.Source = source
	s.Parent = parent
	return s
end
local count = 0
"""


def long_string(text: str) -> str:
    level = 0
    while ("]" + "=" * level + "]") in text:
        level += 1
    eq = "=" * level
    # Açılıştan hemen sonraki satır sonu Luau'da yutulur; içeriği birebir korumak için bir tane ekliyoruz.
    return f"[{eq}[\n{text}]{eq}]"


def classify(filename: str):
    if filename.endswith(".server.luau"):
        return "Script", filename[: -len(".server.luau")]
    if filename.endswith(".client.luau"):
        return "LocalScript", filename[: -len(".client.luau")]
    if filename.endswith(".luau"):
        return "ModuleScript", filename[: -len(".luau")]
    return None, None


def build_sync_code() -> str:
    lines = [PRELUDE]
    for directory, parent_expr, folder_name in MAPPING:
        var = "f_" + folder_name
        lines.append(f"local {var} = folder({parent_expr}, {folder_name!r})")
        for filename in sorted(os.listdir(os.path.join(ROOT, directory))):
            class_name, name = classify(filename)
            if class_name is None:
                continue
            with open(os.path.join(ROOT, directory, filename), encoding="utf-8") as handle:
                source = handle.read()
            if "--no-devchecks" in sys.argv and filename == "Config.luau":
                assert "STUDIO_DEV_CHECKS = true" in source
                source = source.replace("STUDIO_DEV_CHECKS = true", "STUDIO_DEV_CHECKS = false")
            lines.append(f"make({var}, {class_name!r}, {name!r}, {long_string(source)})")
            lines.append("count += 1")
    lines.append('return "yüklendi: " .. count .. " betik"')
    return "\n".join(lines)


def build_subdir_calls():
    """Alt klasörler (ör. src/visual/meshes: Blender mesh verisi) ayrı çağrılarla, dosya başına bir çağrı
    (büyük veri tek istekte gitmesin). Ana senkron klasörü yeniden kurduğundan onun ardından çalışır."""
    calls = []
    for directory, parent_expr, folder_name in MAPPING:
        base = os.path.join(ROOT, directory)
        for sub in sorted(os.listdir(base)):
            subpath = os.path.join(base, sub)
            if not os.path.isdir(subpath) or sub.startswith((".", "_")):
                continue
            for filename in sorted(os.listdir(subpath)):
                class_name, name = classify(filename)
                if class_name is None:
                    continue
                with open(os.path.join(subpath, filename), encoding="utf-8") as handle:
                    source = handle.read()
                code = "\n".join([
                    f"local root = {parent_expr}:WaitForChild({folder_name!r})",
                    f"local sub = root:FindFirstChild({sub!r})",
                    "if not sub then",
                    '\tsub = Instance.new("Folder")',
                    f"\tsub.Name = {sub!r}",
                    "\tsub.Parent = root",
                    "end",
                    f"local old = sub:FindFirstChild({name!r})",
                    "if old then old:Destroy() end",
                    f"local s = Instance.new({class_name!r})",
                    f"s.Name = {name!r}",
                    f"s.Source = {long_string(source)}",
                    "s.Parent = sub",
                    'return "ok"',
                ])
                calls.append((f"{folder_name}/{sub}/{name}", code))
    return calls


def _studio_require(match: "re.Match[str]") -> str:
    """Göreli require yolunu Studio karşılığına çevirir (alt klasörler dahil)."""
    path = match.group(1)
    parts = path.split("/")
    # src/shared altındaki modüller ReplicatedStorage.Shared'de
    if "src" in parts and parts[-2:-1] == ["shared"]:
        return f'require(game:GetService("ReplicatedStorage").Shared.{parts[-1]})'
    expr = "script.Parent"
    for part in parts:
        if part == ".":
            continue
        if part == "..":
            expr += ".Parent"
        else:
            expr += f".{part}"
    return f"require({expr})"


def build_test_code() -> str:
    lines = [PRELUDE, 'local tests = folder(game:GetService("ServerStorage"), "Testler")']
    tests_root = os.path.join(ROOT, "tests")
    for directory, _, files in sorted(os.walk(tests_root)):
        relative = os.path.relpath(directory, tests_root)
        parent = "tests"
        if relative != ".":
            # alt klasör (ör. tests/sim) → Testler.sim
            for part in relative.split(os.sep):
                lines.append(f"do local p = {parent}:FindFirstChild({part!r}) or folder({parent}, {part!r}) end")
                parent = f"{parent}[{part!r}]"
        for filename in sorted(files):
            if not filename.endswith(".luau"):
                continue
            name = filename[: -len(".luau")]
            with open(os.path.join(directory, filename), encoding="utf-8") as handle:
                source = handle.read()
            # Dosya yolu require'larını Studio karşılıklarına çevir.
            source = re.sub(r'require\("(\.{1,2}/[\w./]+)"\)', _studio_require, source)
            if name in ("run", "long") and relative == ".":
                source += "\nreturn true\n"
            lines.append(f"make({parent}, 'ModuleScript', {name!r}, {long_string(source)})")
    entry = "long" if "--long" in sys.argv else "run"
    # Studio MCP isteği ~5 dk'da zaman aşımına uğruyor; uzun koşular için testler Studio içinde
    # task.delay ile (MCP yanıtı gittikten sonra) arka planda çalışır, sonuç ServerStorage.KK_TestSonuc'a yazılır ve main()
    # bunu aralıklarla okur.
    # _G Studio'da çalıştırmalar arasında kalıcı: normal koşuda uzun bayrağını temizle
    if entry == "run":
        lines.append("_G.KEDI_LONG = nil")
    lines.append("local ServerStorage = game:GetService('ServerStorage')")
    lines.append("local old = ServerStorage:FindFirstChild('KK_TestSonuc') if old then old:Destroy() end")
    lines.append("local sonuc = Instance.new('StringValue') sonuc.Name = 'KK_TestSonuc' sonuc.Value = 'ÇALIŞIYOR' sonuc.Parent = ServerStorage")
    lines.append(f"local entry = tests:FindFirstChild({entry!r})")
    lines.append(f'if entry == nil then tests:Destroy() sonuc.Value = "BİRİM TEST HATA: tests/{entry}.luau yok" return sonuc.Value end')
    lines.append("task.delay(2, function()")
    lines.append("\tlocal ok, err = pcall(require, entry)")
    lines.append("\ttests:Destroy()")
    lines.append('\tsonuc.Value = if ok then "BİRİM TEST TAMAM" else ("BİRİM TEST HATA: " .. tostring(err))')
    lines.append("end)")
    lines.append('return "BAŞLADI"')
    return "\n".join(lines)


POLL = 'local v = game:GetService("ServerStorage"):FindFirstChild("KK_TestSonuc") return if v then v.Value else "YOK"'


def main() -> int:
    client = StudioClient()
    try:
        if "--test" not in sys.argv:
            print(client.text("execute_luau", {"code": build_sync_code(), "datamodel_type": "Edit"}, timeout=120))
            subs = build_subdir_calls()
            for label, code in subs:
                result = client.text("execute_luau", {"code": code, "datamodel_type": "Edit"}, timeout=120)
                if result != "ok":
                    print(f"alt klasör {label}: {result}")
                    return 1
            if subs:
                print(f"alt klasör: {len(subs)} modül")
            return 0
        started = client.text("execute_luau", {"code": build_test_code(), "datamodel_type": "Edit"}, timeout=120)
        if started != "BAŞLADI":
            print(started)
            return 1
        deadline = time.time() + 1800
        while time.time() < deadline:
            time.sleep(5)
            try:
                value = client.text("execute_luau", {"code": POLL, "datamodel_type": "Edit"}, timeout=60)
            except Exception:
                continue  # Studio test çalıştırırken meşgul olabilir
            if value != "ÇALIŞIYOR":
                print(value)
                return 0 if value == "BİRİM TEST TAMAM" else 1
        print("BİRİM TEST HATA: 30 dk içinde bitmedi")
        return 1
    finally:
        client.close()


if __name__ == "__main__":
    sys.exit(main())
