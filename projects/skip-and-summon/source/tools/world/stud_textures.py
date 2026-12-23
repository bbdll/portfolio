# Procedural stud albedo + tangent-space normal. One tile, original, no third-party ids.
# Run: /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/world/stud_textures.py -- art/textures

import math
import struct
import sys
import zlib


def chunk(tag: bytes, data: bytes) -> bytes:
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)


def write_png(path: str, width: int, height: int, rgba: bytes) -> None:
    rows = []
    stride = width * 4
    for y in range(height):
        rows.append(b"\x00" + rgba[y * stride : (y + 1) * stride])
    raw = b"".join(rows)
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as handle:
        handle.write(png)


def build(size: int) -> tuple[bytes, bytes]:
    albedo = bytearray(size * size * 4)
    normal = bytearray(size * size * 4)
    center = (size - 1) / 2
    stud = size * 0.34
    bevel = size * 0.08
    inner = stud - bevel
    for y in range(size):
        for x in range(size):
            dx = x - center
            dy = (size - 1 - y) - center
            dist = math.sqrt(dx * dx + dy * dy)
            nx, ny, nz = 0.0, 0.0, 1.0
            shade = 236
            if dist < inner:
                shade = 255
            elif dist < stud and dist > 1e-4:
                t = (dist - inner) / bevel
                horiz = t * 0.9
                nx = dx / dist * horiz
                ny = dy / dist * horiz
                nz = math.sqrt(max(0.0, 1.0 - nx * nx - ny * ny))
                shade = int(214 + (1.0 - t) * 30)
            elif dist < stud + size * 0.035:
                shade = 198
            i = (y * size + x) * 4
            albedo[i] = shade
            albedo[i + 1] = shade
            albedo[i + 2] = shade
            albedo[i + 3] = 255
            normal[i] = int((nx * 0.5 + 0.5) * 255)
            normal[i + 1] = int((ny * 0.5 + 0.5) * 255)
            normal[i + 2] = int((nz * 0.5 + 0.5) * 255)
            normal[i + 3] = 255
    return bytes(albedo), bytes(normal)


def main() -> None:
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    else:
        argv = []
    out_dir = argv[0] if argv else "art/textures"
    size = 128
    albedo, normal = build(size)
    write_png(out_dir + "/stud_albedo.png", size, size, albedo)
    write_png(out_dir + "/stud_normal.png", size, size, normal)
    print("wrote", out_dir + "/stud_albedo.png", "and stud_normal.png", size)


if __name__ == "__main__":
    main()
