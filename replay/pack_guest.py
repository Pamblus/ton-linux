import struct
def pack_ram(mem,out,prefix):
    ids=[]
    for k in range(247):
        d=mem[k*51000:(k+1)*51000]
        if not any(d):continue
        ids.append(k)
        d=struct.pack('>12750I',*struct.unpack('<12750I',d.ljust(51000,b'\0')))
        groups=[i for i in range(25) if any(d[i*2040:(i+1)*2040])]
        cells=[]
        def add(x,refs):
            cells.append(bytes([len(refs),len(x)*2])+x+b''.join(j.to_bytes(3,'big') for j in refs))
        for ordn,i in enumerate(groups):
            kx=len(cells)
            add(bytes([i]),[kx+1]+([kx+18] if ordn+1<len(groups) else []))
            q=d[i*2040:(i+1)*2040]
            for j in range(17):
                add(q[j*120:(j+1)*120],[kx+2+4*m for m in range(4)] if not j else [kx+j+2] if j%4 else [])
        raw=b''.join(cells)
        (out/f'{prefix}{k}.boc').write_bytes(bytes.fromhex('b5ee9c720304')+len(cells).to_bytes(3,'big')+bytes.fromhex('000001000000')+len(raw).to_bytes(4,'big')+bytes(3)+raw)
    return ids
