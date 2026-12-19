#!/usr/bin/env python3
"""Convert a Zan UiDriver pixel dump (ZPX1, BGRA rows) to PNG. Usage: zpx2png.py in.zpx out.png"""
import struct, sys, zlib

def main(src, dst):
    data = open(src, 'rb').read()
    if data[:4] != b'ZPX1':
        sys.exit('not a ZPX1 dump')
    x, y, w, h, bpp = struct.unpack('<5I', data[4:24])
    px = data[24:]
    rows = []
    for r in range(h):
        row = px[r * w * 4:(r + 1) * w * 4]
        out = bytearray(b'\x00')
        for i in range(0, len(row), 4):
            b, g, rr, a = row[i:i + 4]
            out += bytes((rr, g, b))
        rows.append(bytes(out))
    raw = b''.join(rows)
    def chunk(t, d):
        c = struct.pack('>I', len(d)) + t + d
        return c + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    png = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0))
    png += chunk(b'IDAT', zlib.compress(raw, 6)) + chunk(b'IEND', b'')
    open(dst, 'wb').write(png)

if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
