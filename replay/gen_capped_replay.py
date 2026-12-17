from pathlib import Path
import re,sys
orig=Path('../continuous-replay/gen_replay.py').resolve()
i=int(sys.argv[3]);tag=f'{i:03d}'
env={'__file__':str(orig),'__name__':'called'}
exec(compile(orig.read_text(),str(orig),'exec'),env)
p=Path('runner/tests',f'replay{tag}.test.tolk')
s=p.read_text()
s=s.replace('import "@acton/fmt"','''import "@acton/fmt"
import "@acton/build"
import "@acton/emulation/testing"
import "@acton/emulation/network"
import "@acton/emulation/config"
import "@acton/types/transaction"
import "@acton/types/message"
import "@acton/tlb/maybe"''')
m=re.search(r'    val beforeGas=gasNow\(\);\n    execute\(mutate s,Run\{budget:(\d+)\},false\);\n    val used=gasNow\(\)-beforeGas;',s)
assert m
boot='s.owner=from;' if i==1 else 'assert(s.owner==from) throw 231;'
body=f'''
    val start=s.steps;
    val stop=start+{int(m[1])};
    testing.setNow(100);
    val code=build("RvCore");
    val from=testing.treasury("offline integrated replay owner").address;
    val addr=address("0:3333333333333333333333333333333333333333333333333333333333333333");
    {boot}
    val (cells,bits,refs)=s.toCell().calculateSizeStrict(160000);
    val account:TlbAccount=TlbAccountInfo{{
        addr:addr,
        storageStat:TlbStorageInfo{{used:TlbStorageUsed{{cells:cells,bits:bits}},storageExtra:TlbStorageExtraNone{{}},lastPaid:100,duePayment:TlbNone{{}}}},
        storage:TlbAccountStorage{{lastTransLt:0,balance:TlbCurrencyCollection{{grams:grams("100"),other:[]}},
        state:TlbAccountStateActive{{stateInit:StateInit{{fixedPrefixLength:null,special:null,code:code,data:s.toCell(),library:null}}}}}}
    }};
    testing.setShardAccount(addr,TlbShardAccount{{account:(account.toCell() as cell as Cell<TlbAccount>),lastTransHash:0,lastTransLt:0}});
    println("GAS_CONFIG {{}}",testing.getConfig().getGasPrices(0));
    var step=start;
    var txCount=0;
    var used=0;
    var maxGas=0;
    var minCap=2000000000;
    var maxCap=0;
    var minHeadroom=2000000000;
    var simComputeFees=0;
    var simRecipientTotal=0;
    while(step<stop){{
       val rxs=net.send(from,createMessage({{bounce:false,dest:addr,value:grams("0.07"),body:Run{{budget:min(10000,stop-step)}}}}));
       val tx=rxs.findTransaction<Run>({{to:addr}})!;
       val desc=tx.description.load();
       assert(desc is TlbTransOrd) throw 231;
       val cp=desc.computePh;
       assert(cp is TlbTrComputeVm && cp.success && !desc.aborted) throw 232;
       val detail=cp.data.load();
       assert(detail.exitCode==0) throw 233;
       val g=detail.gasUsed as int;
       val lim=detail.gasLimit as int;
       assert(g<=lim) throw 234;
       val next=net.runGetMethod<int>(addr,"progress");
       assert(next>step && next<=stop) throw 235;
       println("CAPPED_MSG {{}} {{}} {{}} {{}}",step,next,g,lim);
       println("CAPPED_FEE {{}} {{}} {{}}",step,cp.gasFees as int,tx.totalFees.grams as int);
       txCount+=1;assert(txCount<800) throw 236;
       used+=g;maxGas=max(maxGas,g);
       minCap=min(minCap,lim);maxCap=max(maxCap,lim);minHeadroom=min(minHeadroom,lim-g);
       simComputeFees+=(cp.gasFees as int);
       simRecipientTotal+=(tx.totalFees.grams as int);
       step=next;
    }}
    s=Storage.fromCell(net.runGetMethod<cell>(addr,"snapshot"));
    println("CAPPED_TOTAL {{}} {{}} {{}} {{}} {{}}",txCount,used,maxGas,minCap,maxCap);
    println("CAPPED_SLACK {{}}",minHeadroom);
    println("CAPPED_SIM_FEES {{}} {{}} {{}}",simComputeFees,simRecipientTotal,simRecipientTotal-simComputeFees);
'''
assert s.count('val step=s.steps;')==1
s=s.replace('val step=s.steps;','val checkpointStep=s.steps;').replace('",step,actualHash,count);','",checkpointStep,actualHash,count);')
s=s.replace(m[0],body)
p.write_text(s)
