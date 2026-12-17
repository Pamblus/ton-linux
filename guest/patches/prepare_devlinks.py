from pathlib import Path
from struct import pack
from hashlib import sha256
START=0x1917c4
end_expected=0x2e1fe4
p=Path('Image.no-redundant-remount')
img=p.read_bytes()
assert sha256(img).hexdigest()=='6cb6e0834fdae62c7ebf45b2eba7abb4fe88c81bf8d062f05bc85752d933e743'
def align(i):return(i+3)&~3
def parse(b):
    i=0
    out=[]
    while b[i:i+6]==b'070701':
        f=[int(b[i+6+k*8:i+14+k*8],16) for k in range(13)]
        z=f[11]
        name=b[i+110:i+110+z]
        assert name.endswith(b'\x00')
        data_at=align(i+110+z)
        data=b[data_at:data_at+f[6]]
        i=align(data_at+f[6])
        out.append((name[:-1].decode(),f,data))
        if name==b'TRAILER!!!\x00':return out,i
    raise ValueError(('newc boundary',i))
orig,oldend=parse(img[START:])
print('archive original consumed',hex(START+oldend),'number',len(orig))
assert START+oldend<=end_expected and all(c==0 for c in img[START+oldend:end_expected])
d={n:(f,p) for n,f,p in orig}
import sys
edge='--edge' in sys.argv
inittab=d['etc/inittab'][1]
commands=[b'null::sysinit:/bin/ln -sf '+t+b' '+n for t,n in [(b'/proc/self/fd',b'/dev/fd'),(b'/proc/self/fd/0',b'/dev/stdin'),(b'/proc/self/fd/1',b'/dev/stdout'),(b'/proc/self/fd/2',b'/dev/stderr')]]
active=[l for l in inittab.splitlines() if l.strip() and not l.startswith(b'#')]
start=active.index(commands[0]);assert active[start:start+4]==commands
active[start:start+4]=([b'null::sysinit:/bin/ln -sf /proc/self/fd/99 /dev/stdout'] if edge else [])+[b'null::sysinit:/bin/ton-devlinks']
newinit=b'# Pinned Buildroot init; same startup actions, with four links grouped.\n'+b'\n'.join(active)+b'\n'
text=Path('devlinks.text').read_bytes()
assert len(text)%4==0
x=64+len(text)
flat=b'bFLT'+pack('>15I',4,64,x,x,x,4096,x,0,1,0,0,0,0,0,0)+text
assert len(flat)==x
Path('ton-devlinks.bflt').write_bytes(flat)
def entry(name,fields,data):
    n=name.encode()+b'\0'
    f=fields.copy();f[6]=len(data);f[11]=len(n)
    head=b'070701'+b''.join(f'{u:08x}'.encode() for u in f)+n
    return head+b'\0'*(align(len(head))-len(head))+data+b'\0'*(align(len(data))-len(data))
new=[]
names=set(d)
assert 'bin/ton-devlinks' not in names
ino=max(f[0] for _,f,_ in orig)+1
for n,f,payload in orig:
    if n=='TRAILER!!!':
        new.append(('bin/ton-devlinks',[ino,0o100755,0,0,1,d['etc/inittab'][0][5],0,0,0,0,0,0,0],flat))
    new.append((n,f,newinit if n=='etc/inittab' else payload))
packed=b''.join(entry(n,f,payload) for n,f,payload in new)
assert len(packed)<=end_expected-START,(len(packed)-(end_expected-START),len(flat),len(inittab)-len(newinit))
got,stop=parse(packed)
g={n:(f,p) for n,f,p in got}
assert set(g)==set(d)|{'bin/ton-devlinks'}
for n in d:
    if n not in ('etc/inittab',):assert d[n]==g[n],n
    else:assert [v for i,v in enumerate(d[n][0]) if i!=6]==[v for i,v in enumerate(g[n][0]) if i!=6]
candidate=img[:START]+packed+b'\0'*(end_expected-START-len(packed))+img[end_expected:]
assert len(candidate)==len(img) and len(got)==len(orig)+1
Path('Image.devlinks-edge' if edge else 'Image.devlinks-single').write_bytes(candidate)
Path('inittab.before').write_bytes(inittab)
Path('inittab.edge' if edge else 'inittab.after').write_bytes(newinit)
print('single flat helper',len(flat),'bytes; new CPIO',len(packed),'slack',end_expected-START-len(packed),'SHA256',sha256(candidate).hexdigest())