#!/usr/bin/env python3
"""Memasang baris "Dynamic Island & Widget" ke halaman Pengaturan secara otomatis.

Pakai (dari folder proyek, mis. ~/hoktifyy):
    python3 tools/pasang_pengaturan.py                 # cari file Pengaturan sendiri
    python3 tools/pasang_pengaturan.py lib/xxx/settings_page.dart

File asli disimpan sebagai .bak. Aman dijalankan ulang.
"""
import pathlib
import re
import sys

root = pathlib.Path('.')
pub = root / 'pubspec.yaml'
if not pub.exists():
    sys.exit('Jalankan dari folder proyek (yang berisi pubspec.yaml).')
pkg = re.search(r'^name:\s*(\S+)', pub.read_text(), re.M).group(1)

if len(sys.argv) > 1:
    target = pathlib.Path(sys.argv[1])
else:
    cands = []
    for f in (root / 'lib').rglob('*.dart'):
        if 'dynamic_island' in f.parts:
            continue
        t = f.read_text(errors='ignore')
        if 'Pengaturan' in t and ('ListView' in t or 'Column(' in t) and 'build(' in t:
            cands.append(f)
    if not cands:
        sys.exit('Tidak menemukan file Pengaturan. Jalankan lagi dengan path file-nya.')
    if len(cands) > 1:
        print('Ada beberapa kandidat, pilih satu dan jalankan ulang dengan path-nya:')
        for c in cands:
            print('  ', c)
        sys.exit(1)
    target = cands[0]

src = target.read_text()
if 'VynoraHomeTile' in src:
    sys.exit(f'{target}: sudah terpasang.')

imp = f"import 'package:{pkg}/dynamic_island/vynora_home_page.dart';\n"
imports = list(re.finditer(r"^import .*?;\s*$", src, re.M))
pos = imports[-1].end() + 1 if imports else 0
src = src[:pos] + imp + src[pos:]

b = src.find('build(')
m = re.compile(r'children:\s*(?:<Widget>)?\[').search(src, b if b >= 0 else 0)
if not m:
    sys.exit('Tidak menemukan daftar children di halaman itu. Tambahkan manual: const VynoraHomeTile()')
tile = "\n          const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: VynoraHomeTile()),"
src = src[:m.end()] + tile + src[m.end():]

target.with_suffix(target.suffix + '.bak').write_text(target.read_text())
target.write_text(src)
print(f'Terpasang di {target} (cadangan: {target.name}.bak).')
print('Jalankan: flutter analyze')
