"""Windows CPU viewport regression. Run with the new executable and optionally --baseline OLD.exe."""
import argparse
import json
from pathlib import Path
import os
import re
import statistics
import struct
import subprocess
import tempfile


def drawing(path, with_text):
    items = []
    for i in range(60000):
        x, y = i % 300 * 20, i // 300 * 20
        shape = (i + i // 300) % 3
        if shape == 0:
            entity = dict(t='line', a=[x - 7, y - 7], b=[x + 7, y + 7])
        elif shape == 1:
            entity = dict(t='circle', c=[x, y], r=6)
        else:
            entity = dict(t='arc', c=[x, y], r=7, a0=10, a1=240)
        items.append(dict(entity, id=i + 1, layer='0', color=0))
    if with_text:
        items.append(dict(t='text', id=60001, layer='0', color=0, p=[3000, 2000], h=7, text='CAD'))
    path.write_text(json.dumps(dict(format='ZanCAD', version=1, currentLayer='0', nextId=len(items) + 1,
                                    entities=items), separators=(',', ':')), encoding='utf8')


def commands(*args):
    return ''.join(f'clickid CmdInput\ntype {value}\nchar 13\nwait 500\n' for value in args)


def capture(name):
    return f'redraw full\ndump pixels {name}.raw\ndump tree {name}.json\n'


def find_canvas(node):
    if node.get('name') == 'cadview':
        return node
    for child in node.get('kids', []):
        result = find_canvas(child)
        if result:
            return result


def pixels(folder, name):
    tree = json.loads((folder / (name + '.json')).read_bytes())
    canvas = find_canvas(tree['root'])
    raw = (folder / (name + '.raw')).read_bytes()
    magic, x, y, w, h, channels = struct.unpack_from('<4s5i', raw)
    assert magic == b'ZPX1' and channels == 4 and len(raw) == 24 + w * h * 4
    left, top = canvas['x'] - x, canvas['y'] - y
    assert 0 <= left < left + canvas['w'] <= w and 0 <= top < top + canvas['h'] <= h
    size = canvas['w'] * 4
    offsets = (24 + ((top + row) * w + left) * 4 for row in range(canvas['h']))
    return b''.join(raw[offset:offset + size] for offset in offsets)


def drive(exe, folder, file, optimized, mixed):
    folder.mkdir()
    script = 'redraw full\nwait 4000\n' + commands('zw', '2800,1900', '3200,2100')
    script += 'move 1016 700\nwait 400\n' + 'redraw full\n' * 9 + capture('near')
    script += 'ev 2 1016 700 2 0 0\nwait 150\n'
    for step in range(1, 10):
        script += f'move {1016 - 96 * step} {700 - 40 * step}\nwait 150\n'
    script += 'ev 3 152 340 2 0 0\nwait 400\n' + capture('far')
    script += commands('zw', '9800,9900', '10200,10100') + capture('empty')
    script += commands('ze') + capture('fit') + 'quit\n'
    driver = folder / 'driver.uis'
    driver.write_text(script, encoding='utf8')
    env = dict(os.environ, HOME=str(folder), USERPROFILE=str(folder), ZAN_UI_SCRIPT=str(driver),
               ZAN_UI_OUT=str(folder), ZANCAD_PAINT_STATS='1', ZANCAD_LANG='zh', ZANCAD_EXEC='',
               ZANCAD_RENDER_BACKEND='cpu', ZANCAD_OPEN=str(file), ZANCAD_AI_URL='', ZANCAD_AI_KEY='')
    env.pop('ZAN_UI_DUMP', None)
    with (folder / 'stderr.log').open('wb') as log:
        subprocess.run([exe], cwd=folder, env=env, creationflags=subprocess.CREATE_NO_WINDOW,
                       startupinfo=hidden_window(), stderr=log, check=True, timeout=120)
    assert 'fail=0 command_errors=0' in (folder / 'results.log').read_text(encoding='utf8')
    records = re.findall(r'paint_us=(\d+).*?gpu=0 visible=(\d+) scale=([\d.]+)',
                         (folder / 'stderr.log').read_text(encoding='utf8'))
    full = 60001 if mixed else 60000
    assert int(records[-1][1]) == full
    # Drop the default camera and measure only the two zoomed windows between full views.
    fit = records[-1][2]
    start = next(i for i, (_, _, scale) in enumerate(records) if scale == fit)
    detail = [(int(us), int(count)) for us, count, scale in records[start:] if scale != fit]
    assert len(detail) >= 10 and any(int(count) == full for _, count, scale in records[:start + 1])
    if optimized and not mixed:
        assert any(count == 0 for _, count in detail) and any(0 < count < full // 5 for _, count in detail)
    else:
        assert all(count == full for _, count in detail)
    assert pixels(folder, 'near') != pixels(folder, 'far') != pixels(folder, 'empty')
    print(folder.name, 'window samples', len(detail), 'median us', statistics.median(v for v, _ in detail),
          'resident counts', sorted(set(n for _, n in detail)), flush=True)


def hidden_window():
    info = subprocess.STARTUPINFO()
    info.dwFlags |= subprocess.STARTF_USESHOWWINDOW
    info.wShowWindow = 0
    return info


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('exe', type=Path)
    parser.add_argument('--baseline', type=Path)
    args = parser.parse_args()
    output = Path(__file__).resolve().parents[1] / 'build'
    output.mkdir(exist_ok=True)
    root = Path(tempfile.mkdtemp(prefix='viewport-', dir=output))
    print(root, flush=True)
    for mixed in (False, True):
        name = 'text' if mixed else 'simple'
        file = root / (name + '.zcad')
        drawing(file, mixed)
        drive(args.exe.resolve(), root / name, file, True, mixed)
        if args.baseline:
            reference = root / (name + '-baseline')
            drive(args.baseline.resolve(), reference, file, False, mixed)
            for view in ('near', 'far', 'empty', 'fit'):
                assert pixels(reference, view) == pixels(root / name, view), (name, view)
                print('PASS', name, view, 'identical canvas', flush=True)


if __name__ == '__main__':
    main()
