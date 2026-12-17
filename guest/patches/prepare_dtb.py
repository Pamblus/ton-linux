from pathlib import Path
import struct,sys
data=bytearray(Path(sys.argv[1]).read_bytes())
magic,total,off,strings,reserve,ver,compat,cpuid,nstr,nstruct=struct.unpack_from('>10I',data)
assert magic==0xd00dfeed and total==len(data)
mem=12582912-len(data)-192
assert struct.unpack_from('>I',data,0x13c)[0]==mem
at=off
stack=[]
cut_start=cut_end=None
while at<off+nstruct:
    token_at=at
    w=struct.unpack_from('>I',data,at)[0]
    at+=4
    if w==1:
        end=data.index(0,at)
        stack.append(data[at:end].decode('ascii'))
        at=(end+4)&~3
        if stack==['','cpus','cpu-map']:
            assert cut_start is None
            cut_start=token_at
    elif w==2:
        if stack==['','cpus','cpu-map']:cut_end=at
        stack.pop()
    elif w==3:
        length=struct.unpack_from('>I',data,at)[0]
        at+=8+(length+3&~3)
    elif w==4: pass
    elif w==9: break
    else:raise ValueError(w)
assert cut_start is not None and cut_end is not None and cut_end>cut_start
delta=cut_end-cut_start
shaved=data[:cut_start]+data[cut_end:]
struct.pack_into('>I',shaved,4,total-delta)
struct.pack_into('>I',shaved,12,strings-delta)
struct.pack_into('>I',shaved,36,nstruct-delta)
shaved.extend(bytes(delta))
assert len(shaved)==total
Path('no-cpu-map.dtb').write_bytes(shaved)
print('same placement bytes',total,'header totalsize',total,'->',total-delta,'unchanged RAM',mem)
