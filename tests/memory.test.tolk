import "@contracts/types"

fun markedPage(marker: int): slice {
    var b = beginCell().storeUint(marker, 32);
    repeat (4) { b.storeUint(0, 232); }
    return b.endCell().beginParse();
}

get fun `test sparse reads and page boundaries survive a rewrite`() {
    var ram: map<uint24, cell> = [];
    assert (readPage(ram, 425).preloadUint(32) == 0) throw 201;
    val tags: array<int> = [0, 1, 4, 5, 16, 17, 424, 425, 104857];
    var i = 0;
    repeat (9) {
        val tag = tags.get(i);
        flushPage(mutate ram, tag, markedPage(tag + 1));
        i += 1;
    }
    flushPage(mutate ram, 4, markedPage(999));
    i = 0;
    repeat (9) {
        val tag = tags.get(i);
        val expected = tag == 4 ? 999 : tag + 1;
        assert (readPage(ram, tag).preloadUint(32) == expected) throw 202;
        i += 1;
    }
    assert (readPage(ram, 34).preloadUint(32) == 0) throw 203;
}

get fun `test all register words round trip across the cell boundary`() {
    var regs: array<int> = [];
    var i = 0;
    repeat (32) {
        regs.push(i * 0x08421084);
        i += 1;
    }
    val restored = unpackRegs(packRegs(regs));
    i = 0;
    repeat (32) {
        assert (restored.get(i) == regs.get(i)) throw 204;
        i += 1;
    }
}
