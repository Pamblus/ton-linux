from pathlib import Path
import hashlib,sys
from inspect_cpio import parse

path=Path(sys.argv[1])
data=bytearray(path.read_bytes())
expected='5f596134705d5aa8e7c8c406695a560d08faaff4a86bc715659e53cbebba6c7e'
assert hashlib.sha256(data).hexdigest()==expected
rows,end=parse(data,0x1917c4)
assert len(rows)==244 and end==0x2e1fe4
assert [n for n,*_ in rows if n.startswith('etc/init.d/')]==['etc/init.d/rcK','etc/init.d/rcS']
assert len([q for q in rows if q[0]=='etc/inittab'])==1
_,p,a,z,mode=next(q for q in rows if q[0]=='etc/inittab')
assert data[p:p+6]==b'070701' # no checksum field for this archive format
needle=b'\n::sysinit:/etc/init.d/rcS\n'
chunk=bytes(data[a:z]);assert chunk.count(needle)==1
i=a+chunk.index(needle)+1
data[i]=ord('#')
assert len(data)==path.stat().st_size
mod,end2=parse(data,0x1917c4)
assert len(mod)==len(rows) and end2==end
Path('Image.no-empty-rcS').write_bytes(data)
print('only byte',hex(i),'changed colon to comment; image SHA256',hashlib.sha256(data).hexdigest())
