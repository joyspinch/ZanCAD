"""Check the CPU canvas of StylePreview.uis using the known 300 x 180 grid fixture."""
from pathlib import Path
import json
import struct
import sys


def find_canvas(node):
    if node.get('name') == 'cadview':
        return node
    for child in node.get('kids', []):
        found = find_canvas(child)
        if found:
            return found


def read_canvas(folder, name):
    tree = json.loads((folder / (name + '.json')).read_bytes())
    canvas = find_canvas(tree['root'])
    pixels = (folder / (name + '.raw')).read_bytes()
    magic, x, y, width, height, channels = struct.unpack_from('<4s5i', pixels)
    assert magic == b'ZPX1' and channels == 4 and len(pixels) == 24 + width * height * 4
    left, top = canvas['x'] - x, canvas['y'] - y
    assert 0 <= left < left + canvas['w'] <= width and 0 <= top < top + canvas['h'] <= height
    start = 24 + (top * width + left) * 4
    return [pixels[i:i + canvas['w'] * 4] for i in range(start, start + width * canvas['h'] * 4, width * 4)]


if __name__ == '__main__':
    root = Path(sys.argv[1])
    styled = read_canvas(root, 'styled')
    original = read_canvas(root, 'original')
    assert styled == read_canvas(root, 'restored'), 'return to preview changed canvas pixels'
    assert original != styled, 'compare did not switch to the original appearance'
    # Windows CPU surface stores blue first. Use the proposed cyan to locate the outer frame.
    cyan = bytes([230, 220, 64, 255])
    counts = [row.count(cyan) for row in styled]
    nonempty = [i for i, n in enumerate(counts) if n]
    left = min(row.find(cyan) // 4 for row in styled if cyan in row)
    right = max(row.rfind(cyan) // 4 for row in styled if cyan in row)
    top, bottom = nonempty[0], nonempty[-1]
    scale = (right - left) / 300
    assert scale > 0 and abs(bottom - top - 180 * scale) < 5
    assert max(counts) < 0.91 * (right - left), 'straight edges lost their gaps'
    # The inside point on the full circle is absent from the quarter arc.
    for x in (left + round(24 * scale), right - round(24 * scale)):
        for y in (top + round(12 * scale), bottom - round(12 * scale)):
            for row in original[y-2:y+3]:
                assert all(row[k] < 150 for k in range(4*(x-2), 4*(x+3), 4)), 'round corner drew an extra circle'
    thin = sum(row.count(cyan) for row in read_canvas(root, 'thin'))
    heavy = sum(row.count(cyan) for row in read_canvas(root, 'heavy'))
    assert thin > 0 and heavy > thin * 2, 'lineweight display did not increase stroke coverage'
    print('Cyan pixels at default width, LWT off and LWT on', sum(counts), thin, heavy)
