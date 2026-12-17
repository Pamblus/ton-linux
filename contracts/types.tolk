struct Devices {
    reserved: uint32
    output: map<uint16, uint8>
    bytesWritten: uint16
    mode: uint2
    phase: uint10
    idle: uint32
    rx: uint16
    keys: cell
    tail: uint32
}

struct Clock {
    cmp: uint64
    mie: uint32
    mtvec: uint32
    scratch: uint32
    epc: uint32
    cause: uint32
    tval: uint32
    interrupts: uint32
    returns: uint32
    entered: uint64
    returned: uint64
}

struct Storage {
    owner: address
    sealed: bool
    waiting: bool

    regs: cell

    csr: uint32
    ram: map<uint24, cell>
    pc: uint32
    steps: uint64
    dev: Cell<Devices>
    clock: Clock
}

struct (0x72697363) Run {
    budget: uint32
}

fun unpackRegs(c: cell): array<int> {
    var t: array<int> = [];
    var a = c.beginParse();
    var b = a.loadRef().beginParse();
    repeat (16) {
        t.push(a.loadUint(32));
    }
    repeat (16) {
        t.push(b.loadUint(32));
    }
    return t;
}

fun packRegs(t: array<int>): cell {
    var a = beginCell();
    var b = beginCell();
    var k = 0;
    repeat (16) {
        a.storeUint(t.get(k), 32);
        b.storeUint(t.get(k + 16), 32);
        k += 1;
    }
    return a.storeRef(b.endCell()).endCell();
}

struct (0x4b455953) Keys {
    bytes: cell
}

struct Block {
    pages: map<uint8, cell>
}

fun zeroPage(): slice {
    return beginCell()
        .storeUint(0, 240)
        .storeUint(0, 240)
        .storeUint(0, 240)
        .storeUint(0, 240)
        .endCell()
        .beginParse();
}

fun getBlock(ram: map<uint24, cell>, tag: int): Block {
    val v = ram.get(tag / 425);
    if (!v.isFound) {
        return Block { pages: [] };
    }
    return Block.fromCell(v.loadValue());
}

fun selectRef(s: slice, i: int): cell
    asm "PLDREFVAR"

fun readPage(ram: map<uint24, cell>, tag: int): slice {
    val found = getBlock(ram, tag).pages.get((tag / 17) % 25);
    if (!found.isFound) {
        return zeroPage();
    }
    var p = found.loadValue().beginParse();
    val j = tag % 17;
    if (j != 0) {
        p = selectRef(p, (j - 1) / 4).beginParse();
        repeat ((j - 1) % 4) {
            p = p.preloadRef().beginParse();
        }
    }
    return p.preloadBits(960);
}

fun flushPage(mutate ram: map<uint24, cell>, tag: int, p: slice) {
    var block = getBlock(ram, tag);
    val id = (tag / 17) % 25;
    val found = block.pages.get(id);
    var root = beginCell().storeSlice(zeroPage()).endCell();
    if (found.isFound) {
        root = found.loadValue();
    } else {
        var q = root;
        repeat (3) {
            q = beginCell().storeSlice(zeroPage()).storeRef(q).endCell();
        }
        root = beginCell()
            .storeSlice(zeroPage())
            .storeRef(q)
            .storeRef(q)
            .storeRef(q)
            .storeRef(q)
            .endCell();
    }
    val x = root.beginParse();
    val j = tag % 17;
    var b = beginCell().storeSlice(j == 0 ? p : x.preloadBits(960));
    var i = 0;
    repeat (4) {
        var node = selectRef(x, i);
        if (j > 0 && (j - 1) / 4 == i) {
            var stack: array<cell> = [];
            repeat ((j - 1) % 4) {
                stack.push(node);
                node = node.beginParse().preloadRef();
            }
            var rest = node.beginParse();
            rest.skipBits(960);
            node = beginCell().storeSlice(p).storeSlice(rest).endCell();
            repeat ((j - 1) % 4) {
                val par = stack.pop();
                node = beginCell()
                    .storeSlice(par.beginParse().preloadBits(960))
                    .storeRef(node)
                    .endCell();
            }
        }
        b.storeRef(node);
        i += 1;
    }
    block.pages.set(id, b.endCell());
    ram.set(tag / 425, block.toCell());
}

struct (0x4c4f4144) Load {
    key: uint24
    block: cell
}

struct (0x5345414c) Seal {
    expected: uint256
}

struct (0x47535441) Start {
    expected: uint64
    limit: uint8
    bytes: cell
}

struct (0x474e5854) Continue {
    expected: uint64
    limit: uint8
}
