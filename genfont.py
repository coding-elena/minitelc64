# G1 mosaics, contiguous and separated. G0 uses C64 ROM at runtime.
from pathlib import Path

# Keep generated font banks with the other build artifacts.
build = Path("build")
build.mkdir(exist_ok=True)
out=bytearray()
for separated in (False,True):
 for n in range(64):
  for y in range(8):
   band=0 if y<3 else 1 if y<5 else 2
   v=(0xf0 if n&(1<<(band*2)) else 0)|(0x0f if n&(2<<(band*2)) else 0)
   if separated: v=0 if y in (2,4,7) else v&0xee
   out.append(v)
(build / 'font.bin').write_bytes(out)

# G2 supplementary symbols and five accent banks, using the existing G0 font.
g0 = Path('g0.bin').read_bytes()
assert len(g0) == 768
symbols = {
 0x21: [8,0,8,8,8,8,0,0], # inverted !
 0x23: [12,16,16,60,16,16,62,0], # pound
 0x24: [0,36,24,60,24,36,0,0], # currency
 0x27: [0,34,20,8,20,34,0,0], # section approximation
 0x2c: [0,8,16,63,16,8,0,0], # left
 0x2d: [0,8,28,42,8,8,0,0], # up
 0x2e: [0,8,4,63,4,8,0,0], # right
 0x2f: [0,8,8,42,28,8,0,0], # down
 0x30: [24,36,36,24,0,0,0,0], # degree
 0x31: [0,8,8,62,8,8,62,0], # plus/minus
 0x32: [24,4,8,16,28,0,0,0], # superscript 2
 0x33: [28,4,12,4,28,0,0,0], # superscript 3
 0x35: [0,0,34,34,34,62,32,32], # micro
 0x37: [0,0,0,24,24,0,0,0], # middle dot
 0x38: [0,0,0,0,0,8,4,24], # cedilla
 0x3c: [32,96,32,36,8,20,30,4], # 1/4
 0x3d: [32,96,32,36,8,4,8,14], # 1/2
 0x3e: [96,32,96,36,8,20,30,4], # 3/4
 0x3f: [8,0,8,16,32,34,28,0], # inverted ?
 0x6a: [0,0,54,73,79,72,55,0], # oe
 0x7a: [55,72,72,79,72,72,55,0], # OE (see mapping below)
 0x7b: [0,0,24,36,56,36,56,32], # sharp s
}
# CEPT G2: uppercase OE at 0x6a, lowercase oe at 0x7a.
symbols[0x6a], symbols[0x7a] = symbols[0x7a], symbols[0x6a]
fallback = g0[(ord('?')-32)*8:(ord('?')-31)*8]
g2 = bytearray()
for code in range(32,128):
 g2.extend(symbols.get(code, bytes(8) if code == 32 else fallback))
for accent in ('grave','acute','circumflex','diaeresis','cedilla'):
 for code in range(32,128):
  rows = list(g0[(code-32)*8:(code-31)*8])
  if chr(code).isalpha() and code < 123:
   if accent == 'cedilla':
    if chr(code) in 'Cc': rows[7] = 0x18
   else:
    body = rows[:]
    while body and not body[0]: body.pop(0)
    while body and not body[-1]: body.pop()
    if chr(code) in 'ij' and body: body = body[2:] or body
    mark = {'grave':[0x20,0x10], 'acute':[0x08,0x10], 'circumflex':[0x10,0x28], 'diaeresis':[0x28,0]}[accent]
    if len(body)>6: body = [body[i*(len(body)-1)//5] for i in range(6)]
    rows = (mark+body+[0]*8)[:8]
  g2.extend(rows)
(build / 'g2.bin').write_bytes(g2)
