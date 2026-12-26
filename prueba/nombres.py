# nombres.py APK NOMBRES.gz: lee un registro por la entrada y le agrega el nombre de la función a cada posición del juego
import sys, re, gzip, zipfile, bisect
apk, nombres = sys.argv[1:3]
desde = {}
with zipfile.ZipFile(apk) as z, open(apk, 'rb') as f:
    for i in z.infolist():
        if i.filename.endswith('.so'):
            f.seek(i.header_offset + 26); n, e = (int.from_bytes(f.read(2), 'little') for _ in range(2))
            desde[i.header_offset + 30 + n + e] = i.filename.split('/')[-1]
pos, nom = [], []
try:
    for l in gzip.open(nombres, 'rt', errors='replace'):
        a = l.rstrip('\n').split(' ', 2)
        if len(a) == 3: pos.append(int(a[0], 16)); nom.append(a[2])
except OSError as e: print('sin nombres:', e)
print('librerias:', {hex(k): v for k, v in desde.items()}, len(pos), 'nombres')
for l in sys.stdin:
    l = l.rstrip('\n'); m = re.search(r'pc ([0-9a-f]{8,16})\s+\S*base\.apk(?:!\S+)? \(offset 0x([0-9a-f]+)\)', l)
    if m:
        lib = desde.get(int(m[2], 16), '?'); p = int(m[1], 16); txt = lib
        if lib == 'libApplicationMain.so' and pos:
            i = bisect.bisect_right(pos, p) - 1; txt += ' ' + nom[i][:150] + ' +' + hex(p - pos[i])
        l = re.sub(r'\S*base\.apk\S*', 'APK', l)[:60] + '  ' + txt
    print(l[:330])
