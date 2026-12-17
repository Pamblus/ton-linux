from pathlib import Path
import re,struct,sys
from pack_guest import pack_ram
N=12582912
frames,logger=map(Path,sys.argv[1:3])
i=int(sys.argv[3]); assert i>=1
log=logger.read_text()
rows=[(int(n),int(pc,16),int(rx)) for _,n,pc,rx in re.findall(r'^STUDYFRAME (\d+) (\d+) ([0-9a-f]+) (\d+)',log,re.M)]
assert len(rows)>i
def get(ix):
 with frames.open('rb') as fd:
    fd.seek(N+ix*(N+212));h=struct.unpack('<53I',fd.read(212));mem=fd.read(N)
 assert len(mem)==N and (h[0],h[1],h[4])==rows[ix]
 return h,mem[:-192]+bytes(192)
a,init=get(i-1);b,ref=get(i)
assert a[0]<b[0]
rxs=[(int(n),int(x,16)) for n,x in re.findall(r'^UART (\d+) ([0-9a-f]{2})$',log,re.M)]
before=bytes(x for n,x in rxs if n<=a[0]);expected=bytes(x for n,x in rxs if n<=b[0])
assert expected.startswith(before) and len(expected)<4096
login=before.endswith(b'buildroot login: ') and a[4]==0
if a[4]!=b[4]:
 assert login and b[4]==5,(a[4],b[4],before[-45:])
if login:assert a[4]==0 and b[4]==5
tag=f'{i:03d}'
root=Path('runner')
fix=root/f'fixture{tag}'
dst=root/f'actual{tag}'
fix.mkdir(exist_ok=False);dst.mkdir(exist_ok=False)
(fix/'uart-before.bin').write_bytes(before)
(fix/'uart-end.bin').write_bytes(expected)
start=[]
if i==1:
 assert a[0]==0
 start=pack_ram(init,fix,'start-')
end=pack_ram(ref,fix,'ref-')
def arr(tx):
 return '['+','.join(f'beginCell().storeUint(0x{tx[j:j+24].hex()},{8*len(tx[j:j+24])}).endCell().beginParse()' for j in range(0,len(tx),24))+']'
def strings(lines):return '\n'.join(lines)
s='''
import "@contracts/RvCore"
import "@contracts/types"
import "@acton/fs"
import "@acton/boc"
import "@acton/io"
import "@acton/fmt"

fun part(name:string):cell{
    var src=boc.decode(fs.readBytes(name)!)!.beginParse();
    var block=Block{pages:[]};
    while(true){
      val k=src.loadUint(8);val node=src.loadRef();
      block.pages.set(k,node);
      if(src.remainingRefsCount()==0){break;}
      src=src.loadRef().beginParse();
    }
    return block.toCell();
}
fun ramMismatch(a:map<uint24,cell>,b:map<uint24,cell>):int{
    var d=0;
    var j=0;
    repeat(247){
       val x=getBlock(a,j*425);val y=getBlock(b,j*425);
       var k=0;
       repeat(25){
         val p=x.pages.get(k);val q=y.pages.get(k);
         var check=p.isFound!=q.isFound;
         if(p.isFound && q.isFound){check=p.loadValue().hash()!=q.loadValue().hash();}
         if(check){
            var z=0;
            repeat(17){
               val id=j*425+k*17+z;
               if(!equalBits(readPage(a,id),readPage(b,id))){
                 d+=1;
                 if(d<=5){println("REPLAY_DIFF {}",id);}
               }
               z+=1;
            }
         }
         k+=1;
       }
       j+=1;
    }
    return d;
}
fun assertUart(dev:Devices, name:string, len:int):void{
    assert(dev.bytesWritten==len) throw 213;
    var want=fs.readBytes(name)!;
    var j=0;
    while(true){
       repeat(want.remainingBitsCount()/8){assert(dev.output.mustGet(j)==want.loadUint(8)) throw 214;j+=1;}
       if(want.remainingRefsCount()==0){break;}
       want=want.loadRef().beginParse();
    }
    assert(j==len) throw 226;
}
get fun TESTNAME(){
'''.replace('TESTNAME',chr(96)+'test continuous cold execution '+tag+chr(96))
if i==1:
 x=a[5:]
 s+=f'''
    val r:array<int> = {list(x[:32])};
    val clk=Clock{{cmp:{x[38]},mie:{x[42]},mtvec:{x[41]},scratch:{x[40]},epc:{x[44]},cause:{x[46]},tval:{x[45]},interrupts:0,returns:0,entered:0,returned:0}};
    val dev=Devices{{reserved:{0x80000000+(x[47]>>3)},output:[],bytesWritten:0,mode:{x[47]&3},phase:{(a[0]-a[3])%1024},idle:{a[2]-a[0]},rx:0,keys:beginCell().endCell(),tail:0}};
    var s=Storage{{owner:address("0:0000000000000000000000000000000000000000000000000000000000000000"),sealed:true,waiting:false,regs:packRegs(r),csr:{x[33]},ram:[],pc:{a[1]},steps:{a[0]},dev:dev.toCell(),clock:clk}};
'''
 s+=strings(f'    s.ram.set({key},part("fixture{tag}/start-{key}.boc"));' for key in start)
 s+='\n    println("REPLAY_RESET {} {}",s.steps,s.toCell().hash());\n'
else:
 prior=f'{i-1:03d}'
 s+=f'''
    var m=boc.decode(fs.readBytes("actual{prior}/meta.boc")!)!.beginParse();
    val recorded=m.loadUint(256);
    val savedCount=m.loadUint(16);
    var s=Storage.fromCell(m.loadRef());
    var i=0;var restored=0;
    repeat(247){{
        val bytes=fs.readBytes(format("actual{prior}/ram-{{}}.boc",i));
        if(bytes!=null){{s.ram.set(i,boc.decode(bytes!)!);restored+=1;}}
        i+=1;
    }}
    assert(restored==savedCount && s.toCell().hash()==recorded && s.steps=={a[0]}) throw 221;
    println("REPLAY_IN {{}} {{}} {{}}",s.steps,recorded,savedCount);
'''
if login:
 s+=f'''
    var d=s.dev.load();
    assert(!s.waiting && d.rx==0 && d.keys.beginParse().remainingBitsCount()==0) throw 222;
    assertUart(d,"fixture{tag}/uart-before.bin",{len(before)});
    d.keys=beginCell().storeUint(0x726f6f740a,40).endCell();
    s.dev=d.toCell();
    println("REPLAY_LOGIN {{}}",s.steps);
'''
s+=f'''
    assert(!s.waiting && s.steps=={a[0]} && s.pc=={a[1]}) throw 210;
    val beforeGas=gasNow();
    execute(mutate s,Run{{budget:{b[0]-a[0]}}},false);
    val used=gasNow()-beforeGas;
    val devOut=s.dev.load();
    println("REPLAY_EXEC {{}} {{}} {{}} {{}}",{a[0]},s.steps,used,devOut.bytesWritten);
    assert(s.steps=={b[0]} && s.pc=={b[1]} && s.csr=={b[38]} &&
           s.regs.hash()==packRegs({list(b[5:37])}).hash()) throw 211;
    assert(devOut.rx=={b[4]} && s.waiting=={"true" if expected.endswith(b'~ # ') and b[4] else "false"}) throw 224;
    val c=s.clock;
    println("REPLAY_CLOCK {{}} {{}} {{}} {{}}",c.cmp,c.interrupts,c.returns,devOut.phase);
    assertUart(devOut,"fixture{tag}/uart-end.bin",{len(expected)});
    var ref:map<uint24,cell> =[];
'''
s+=strings(f'    ref.set({key},part("fixture{tag}/ref-{key}.boc"));' for key in end)
s+=f'''
    if(s.ram.toCell().hash()!=ref.toCell().hash()){{
        val bad=ramMismatch(s.ram,ref);
        println("REPLAY_RAMDIFF {{}}",bad);assert(bad==0) throw 212;
    }}
    val actualHash=s.toCell().hash();
    var k=0;var count=0;
    repeat(247){{
        val d=s.ram.get(k);
        if(d.isFound){{
           assert(fs.writeBytes(format("actual{tag}/ram-{{}}.boc",k),boc.encode(d.loadValue(),{{crc32:true}}))) throw 225;
           count+=1;
        }}
        k+=1;
    }}
    val step=s.steps;
    s.ram=[];
    val meta=beginCell().storeUint(actualHash,256).storeUint(count,16).storeRef(s.toCell()).endCell();
    assert(fs.writeBytes("actual{tag}/meta.boc",boc.encode(meta,{{crc32:true}}))) throw 223;
    println("REPLAY_OUT {{}} {{}} {{}}",step,actualHash,count);
}}
'''
(root/'tests'/f'replay{tag}.test.tolk').write_text(s)
print(i,a[0],b[0],hex(a[1]),hex(b[1]),len(before),len(expected),len(end),'login',login)
