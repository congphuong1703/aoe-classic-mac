import os
import struct
import subprocess
import sys
import tempfile
import zlib

ICNS_SIZES = (16, 32, 64, 128, 256, 512, 1024)
RT_ICON, RT_GROUP_ICON = 3, 14


def find_exe(game_dir):
    for name in sorted(os.listdir(game_dir)):
        if name.lower() == "empiresx.exe":
            return os.path.join(game_dir, name)
    raise SystemExit("no empiresx.exe in %s" % game_dir)


def _resources(data):
    if data[:2] != b"MZ":
        raise SystemExit("not a PE file")
    pe = struct.unpack_from("<I", data, 0x3C)[0]
    if data[pe:pe + 4] != b"PE\0\0":
        raise SystemExit("not a PE file")
    nsec, = struct.unpack_from("<H", data, pe + 6)
    optsz, = struct.unpack_from("<H", data, pe + 20)
    opt = pe + 24
    dirs = opt + (96 if struct.unpack_from("<H", data, opt)[0] == 0x10B else 112)
    res_rva, = struct.unpack_from("<I", data, dirs + 16)
    sections = [struct.unpack_from("<IIII", data, opt + optsz + i * 40 + 8) for i in range(nsec)]

    def offset(rva):
        for vsize, va, rsize, raw in sections:
            if va <= rva < va + max(vsize, rsize):
                return rva - va + raw
        raise SystemExit("no resources")

    base = offset(res_rva)

    def children(off):
        named, ids = struct.unpack_from("<HH", data, base + off + 12)
        return [struct.unpack_from("<II", data, base + off + 16 + i * 8) for i in range(named + ids)]

    found = {}
    for rtype, t in children(0):
        if rtype not in (RT_ICON, RT_GROUP_ICON) or not t & 0x80000000:
            continue
        for rid, n in children(t & 0x7FFFFFFF):
            if not n & 0x80000000:
                continue
            lang = children(n & 0x7FFFFFFF)[0][1]
            rva, size = struct.unpack_from("<II", data, base + lang)
            found.setdefault(rtype, []).append((rid, data[offset(rva):offset(rva) + size]))
    return found


def _decode_dib(blob):
    hsize, w, h2, _, bpp = struct.unpack_from("<IiiHH", blob, 0)
    h = h2 // 2
    colors = struct.unpack_from("<I", blob, 32)[0] or (1 << bpp if bpp <= 8 else 0)
    pal = [blob[hsize + i * 4:hsize + i * 4 + 4] for i in range(colors)]
    px = hsize + colors * 4
    stride = ((w * bpp + 31) // 32) * 4
    mstride = ((w + 31) // 32) * 4
    mask = px + stride * h
    out = bytearray()
    for row in range(h - 1, -1, -1):
        line = px + row * stride
        for x in range(w):
            if bpp == 32:
                b, g, r, a = blob[line + x * 4:line + x * 4 + 4]
            else:
                if bpp == 24:
                    b, g, r = blob[line + x * 3:line + x * 3 + 3]
                elif bpp == 8:
                    b, g, r = pal[blob[line + x]][:3]
                elif bpp == 4:
                    byte = blob[line + x // 2]
                    b, g, r = pal[(byte >> 4) if x % 2 == 0 else (byte & 15)][:3]
                else:
                    raise SystemExit("unsupported icon depth %d" % bpp)
                a = 0 if (blob[mask + row * mstride + x // 8] >> (7 - x % 8)) & 1 else 255
            out += bytes((r, g, b, a))
    return w, h, bytes(out)


def load_icon(exe):
    res = _resources(open(exe, "rb").read())
    if not res.get(RT_GROUP_ICON):
        raise SystemExit("no icon in %s" % exe)
    icons = dict(res.get(RT_ICON, []))
    group = res[RT_GROUP_ICON][0][1]
    count, = struct.unpack_from("<H", group, 4)
    best = None
    for i in range(count):
        w, h, _, _, _, bpp, _, iid = struct.unpack_from("<BBBBHHIH", group, 6 + i * 14)
        key = ((w or 256) * (h or 256), bpp)
        if iid in icons and (best is None or key > best[0]):
            best = (key, iid)
    if best is None:
        raise SystemExit("no icon in %s" % exe)
    return _decode_dib(icons[best[1]])


def render(icon, size):
    w, h, rgba = icon
    pad = size // 16
    inner = size - 2 * pad
    out = bytearray(size * size * 4)
    for y in range(inner):
        sy = y * h // inner
        for x in range(inner):
            sx = x * w // inner
            o = ((y + pad) * size + x + pad) * 4
            out[o:o + 4] = rgba[(sy * w + sx) * 4:(sy * w + sx) * 4 + 4]
    return bytes(out)


def png(size, rgba):
    def chunk(tag, body):
        return struct.pack(">I", len(body)) + tag + body + struct.pack(">I", zlib.crc32(tag + body))
    rows = b"".join(b"\0" + rgba[y * size * 4:(y + 1) * size * 4] for y in range(size))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))


def write_icns(game_dir, out):
    icon = load_icon(find_exe(game_dir))
    with tempfile.TemporaryDirectory() as tmp:
        iconset = os.path.join(tmp, "AOE.iconset")
        os.mkdir(iconset)
        for size in ICNS_SIZES:
            data = png(size, render(icon, size))
            if size <= 512:
                open(os.path.join(iconset, "icon_%dx%d.png" % (size, size)), "wb").write(data)
            if size >= 32:
                half = size // 2
                open(os.path.join(iconset, "icon_%dx%d@2x.png" % (half, half)), "wb").write(data)
        subprocess.run(["/usr/bin/iconutil", "-c", "icns", "-o", out, iconset], check=True)


if __name__ == "__main__":
    write_icns(sys.argv[1], sys.argv[2])
