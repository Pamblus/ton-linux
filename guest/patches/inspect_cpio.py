from pathlib import Path
import re,sys

def parse(b, start):
    p=start
    rows=[]
    while b[p:p+6] in (b'070701',b'070702'):
        raw=b[p+6:p+110]
        if len(raw)!=104 or not re.fullmatch(b'[0-9a-fA-F]{104}',raw):break
        vals=[int(raw[i:i+8],16) for i in range(0,104,8)]
        size,ns=vals[6],vals[11]
        if not 1<=ns<=4096:break
        name=b[p+110:p+110+ns]
        if not name.endswith(b'\0') or b'\0' in name[:-1]:break
        at=start+(((p+110+ns-start)+3)&~3)
        end=at+size
        if end>len(b):break
        rows.append((name[:-1].decode('utf-8','replace'),p,at,end,vals))
        p=start+(((end-start)+3)&~3)
        if rows[-1][0]=='TRAILER!!!':
            return rows,p
    return [],0
