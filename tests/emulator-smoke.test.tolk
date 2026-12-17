import "@contracts/RvCore"
import "@contracts/types"

get fun `test two RV32I instructions mutate contract state`() {
    var regs: array<int> = [];
    repeat (32) { regs.push(0); }
    val dev = Devices {
        reserved: 0, output: [], bytesWritten: 0, mode: 3, phase: 0,
        idle: 0, rx: 0, keys: beginCell().endCell(), tail: 0
    };
    val clk = Clock {
        cmp: 0, mie: 0, mtvec: 0, scratch: 0, epc: 0, cause: 0, tval: 0,
        interrupts: 0, returns: 0, entered: 0, returned: 0
    };
    var state = Storage {
        owner: address("0:0000000000000000000000000000000000000000000000000000000000000000"),
        sealed: true, waiting: false, regs: packRegs(regs), csr: 8, ram: [],
        pc: 0x80000000, steps: 0, dev: dev.toCell(), clock: clk
    };
    // addi x5, x0, 42 ; addi x6, x5, 3. This core stores numeric words in page cells.
    var page = beginCell().storeUint(0x02a00293, 32).storeUint(0x00328313, 32);
    repeat (4) { page.storeUint(0, 224); }
    flushPage(mutate state.ram, 0, page.endCell().beginParse());
    execute(mutate state, Run{budget: 2}, false);
    val out = unpackRegs(state.regs);
    assert (out.get(0) == 0) throw 250;
    assert (out.get(5) == 42) throw 251;
    assert (out.get(6) == 45) throw 252;
    assert (state.steps == 2 && state.pc == 0x80000008) throw 253;
}
