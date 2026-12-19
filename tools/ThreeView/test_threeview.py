"""Smoke-test the CLI and the topology of an orthographic box."""
import subprocess
import sys
import tempfile
from collections import Counter
from pathlib import Path
from PIL import Image

exe = Path(sys.argv[1]).resolve()
with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    mask = Image.new('RGBA', (48, 72))
    mask.save(root / 'empty.png')
    mask.paste('white', (5, 5, 43, 67))
    mask.save(root / 'box.png')
    Image.new('RGB', (48, 72), 'white').save(root / 'opaque.png')

    def call(expected, name='box.png', out='box.obj', rows='80'):
        proc = subprocess.run([exe, name, 'box.png', 'box.png', out, '160', rows],
                              cwd=root, timeout=30, capture_output=True)
        assert proc.returncode == expected, (proc.returncode, proc.stderr)

    call(1, rows='0')
    call(2, out='box.stl')
    call(3, name='empty.png')
    call(3, name='opaque.png')
    call(0)
    obj = root / 'box.obj'
    original = obj.read_bytes()
    call(2)
    assert original == obj.read_bytes()
    edges = Counter()
    count = 0
    for line in original.decode().splitlines():
        if line.startswith('v '):
            count += 1
        if line.startswith('f '):
            a, b, c = map(int, line.split()[1:])
            assert 1 <= min(a, b, c) <= max(a, b, c) <= count
            assert len({a, b, c}) == 3
            edges.update([(a, b), (b, c), (c, a)])
    assert edges and all(edges[i, j] == edges[j, i] == 1 for i, j in edges)
    print('CLI and box geometry OK')
