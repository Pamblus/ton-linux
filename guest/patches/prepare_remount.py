from pathlib import Path
from hashlib import sha256
p=Path('Image.no-empty-rcS')
x=p.read_bytes()
assert sha256(x).hexdigest()=='586a12b2bd4528ae156a9ca3616aec6393bf7b72cdd927b3d7a71038bfd99f5a'
needle=b'::sysinit:/bin/mount -o remount,rw /\n'
start,end=0x23b728,0x23b728+1283
blob=x[start:end]
assert blob.count(needle)==1
a=start+blob.index(needle)
# in-place only in validated /etc/inittab; leave archive layout and every other file unchanged.
y=x[:a]+b'#'+x[a+1:]
assert len(x)==len(y) and sum(i!=j for i,j in zip(x,y))==1
Path('Image.no-redundant-remount').write_bytes(y)
print(hex(a),sha256(y).hexdigest(),y[a:a+len(needle)].decode().strip())