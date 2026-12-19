#!/usr/bin/env python3
"""Build ZanCAD's vector master, macOS PNG and Windows ICO with Python 3."""
import math
import os
import struct
import sys
import zlib

# All geometry uses a 128-unit artboard. The diagonal folds underneath
# the upper rail, and the lower rail terminates at a CAD snap marker.
TOP, BOTTOM = '153963', '06142F'


def artwork(size):
    def rect(color, x, y, w, h):
        return color, [(x,y), (x+w,y), (x+w,y+h), (x,y+h)]

    if size >= 48:
        for x in (31, 96):
            yield rect('346087', x, 13, 1, 102)
            yield rect('346087', 13, x, 102, 1)
    if size <= 24:
        yield '5DDEFF', [(24,88), (80,40), (104,40), (48,88)]
        yield rect('F6FCFF', 24,24,80,16)
        yield rect('1DD8EC', 24,88,56,16)
        yield rect('FFBD46', 88,84,20,24)
        return
    yield '78E5FF', [(23,86), (78,42), (105,42), (50,86)]
    yield '2F9EEE', [(78,42), (105,42), (87,56), (65.5,52)]
    yield 'F4FBFF', [(33,24), (105,24), (105,42), (23,42)]
    yield '19CFE9', [(23,86), (50,86), (72,104), (23,104)]
    yield '4AF4ED', [(50,86), (79,86), (79,104), (72,104)]
    yield rect('FFBC46', 85,84,22,22)
    yield rect('0B213F', 91,90,10,10)


def vector():
    lines = [f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128">
  <title>ZanCAD</title>
  <defs><linearGradient id="navy" x2="0" y2="1">
    <stop stop-color="#{TOP}"/><stop offset="1" stop-color="#{BOTTOM}"/>
  </linearGradient></defs>
  <rect x="3" y="3" width="122" height="122" rx="27" fill="url(#navy)"/>''']
    for color, points in artwork(1024):
        coords = ' '.join(f'{x},{y}' for x, y in points)
        lines.append(f'  <polygon fill="#{color}" points="{coords}"/>')
    return '\n'.join(lines + ['</svg>', ''])


def render(size):
    # Supersample scanlines in each size separately. Collapse solid spans
    # directly and average premultiplied colors only at shape boundaries.
    aa = 16 if size < 128 else 4
    scale = size*aa/128
    shapes = [(bytes.fromhex(c), pts) for c, pts in artwork(size)]
    gradient = list(zip(bytes.fromhex(TOP), bytes.fromhex(BOTTOM)))
    for row in range(size):
        t = max(0, min(1, ((row+.5)*128/size-3)/122))
        bg = bytes(round(a+(b-a)*t) for a,b in gradient)
        samples = []
        for i in range(aa):
            y = (row*aa+i+.5)/scale
            line = bytearray(size*aa*4)
            if 3 <= y <= 125:
                d = max(0, abs(y-64)-34)
                left = round((30-math.sqrt(27**2-d*d))*scale)
                right = size*aa-left
                line[left*4:right*4] = (bg+b'\xff')*(right-left)
                for color, pts in shapes:
                    cuts = [round(scale*(x+(y-v)*(u-x)/(w-v)))
                            for (x,v),(u,w) in zip(pts, pts[1:]+pts[:1])
                            if min(v,w) <= y < max(v,w)]
                    if cuts:
                        a,b = sorted(cuts)
                        line[a*4:b*4] = (color+b'\xff')*(b-a)
            samples.append(line)
        result = bytearray()
        for x in range(0, size*aa*4, aa*4):
            block = b''.join(line[x:x+aa*4] for line in samples)
            if block == block[:4]*(aa*aa):
                result.extend(block[:4])
            else:
                count = sum(block[3::4])//255
                result.extend(round(sum(block[i::4])/count) for i in range(3))
                result.append(round(count*255/(aa*aa)))
        yield bytes(result)


def png_bytes(size, rows):
    raw = b"".join(b"\x00" + r for r in rows)

    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr)
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def ico_bytes(images):
    # ICO with PNG-compressed entries (supported since Windows Vista).
    header = struct.pack("<HHH", 0, 1, len(images))
    offset = 6 + 16 * len(images)
    entries = b""
    blobs = b""
    for size, data in images:
        dim = 0 if size >= 256 else size
        entries += struct.pack("<BBBBHHII", dim, dim, 0, 0, 1, 32, len(data), offset + len(blobs))
        blobs += data
    return header + entries + blobs


def main():
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
    os.makedirs(root, exist_ok=True)
    with open(os.path.join(root, "icon.svg"), "wb") as f:
        f.write(vector().encode())
    big = 1024 if len(sys.argv) < 2 else int(sys.argv[1])
    with open(os.path.join(root, "icon.png"), "wb") as f:
        f.write(png_bytes(big, render(big)))
    ico = [(n, png_bytes(n, render(n))) for n in (16, 20, 24, 32, 40, 48, 64, 96, 128, 256)]
    with open(os.path.join(root, "icon.ico"), "wb") as f:
        f.write(ico_bytes(ico))
    print("wrote assets/icon.png (%d px) and assets/icon.ico" % big)


if __name__ == "__main__":
    main()
