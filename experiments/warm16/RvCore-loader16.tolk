import "types"

contract RvCore {
    storage: Storage
    incomingMessages: Run | Keys | Load16 | Seal | Start | Continue
}

fun sx(x: int, bits: int): int {
    val m = 1 << (bits - 1);
    return (x ^ m) - m;
}

fun onInternalMessage(in: InMessage) {
    if (in.body.isEmpty()) {
        return;
    }
    var s = Storage.fromCell(contract.getData());
    val op = in.body.preloadUint(32);
    assert (
        in.senderAddress == s.owner ||
        (op == 0x474e5854 && in.senderAddress == contract.getAddress())
    ) throw 110;
    var limit = 0;
    if (!s.sealed) {
        if (op == 0x4c443136) {
            loadLen(in.body,56,1);
            val chunk = Load16.fromSlice(in.body);
            validateLoad16(chunk.key,chunk.block);
            s.ram.set(chunk.key, chunk.block);
        } else {
            loadLen(in.body,288,0);
            assert (
                op == 0x5345414c && Seal.fromSlice(in.body).expected == s.ram.toCell().hash()
            ) throw 142;
            s.sealed = true;
            s.waiting = true;
        }
    } else if (op == 0x474e5854) {
        val go = Continue.fromSlice(in.body);
        assert (!s.waiting && go.expected == s.steps) throw 156;
        limit = go.limit;
    } else if (op == 0x4b455953 || op == 0x47535441) {
        assert (s.waiting) throw 154;
        s.waiting = false;
        var d = s.dev.load();
        assert (d.rx * 8 == d.keys.beginParse().remainingBitsCount()) throw 151;
        if (op == 0x47535441) {
            val start = Start.fromSlice(in.body);
            assert (start.expected == s.steps) throw 156;
            limit = start.limit;
            d.keys = start.bytes;
        } else {
            d.keys = Keys.fromSlice(in.body).bytes;
        }
        val bits = d.keys.beginParse().remainingBitsCount();
        assert (
            bits > 0 && bits % 8 == 0 && d.keys.beginParse().remainingRefsCount() == 0
        ) throw 152;
        d.rx = 0;
        d.tail = 0;
        d.bytesWritten = 0;
        d.output = [];
        s.dev = d.toCell();
    } else {
        assert (!s.waiting && op == 0x72697363) throw 143;
        val msg = Run.fromSlice(in.body);
        assert (msg.budget > 0) throw 164;
        execute(mutate s, msg, true);
    }
    if (op == 0x474e5854 || op == 0x47535441) {
        assert (limit >= 1 && limit <= 160 && in.valueCoins >= 70000000) throw 157;
        execute(mutate s, Run { budget: 10000 }, true);
        if (!s.waiting && limit > 1 && in.valueCoins >= 145000000) {
            val nextMsg = createMessage({ bounce: BounceMode.NoBounce, value: 0, dest: contract.getAddress(), body: Continue {
                    expected: s.steps,
                    limit: limit - 1,
                } });
            nextMsg.send(SEND_MODE_CARRY_ALL_REMAINING_MESSAGE_VALUE);
        } else if (in.valueCoins >= 80000000) {
            val refund = createMessage({ bounce: BounceMode.NoBounce, value: 0, dest: s.owner });
            refund.send(SEND_MODE_CARRY_ALL_REMAINING_MESSAGE_VALUE);
        }
    }
    contract.setData(s.toCell());
}

fun gasNow(): int
    asm "GASCONSUMED"

fun execute(mutate s: Storage, msg: Run, limited: bool) {
    var dev = s.dev.load();
    var clk = s.clock;
    val finish = s.steps + msg.budget;
    var left: int = msg.budget;
    var pc: int = s.pc;
    var r = unpackRegs(s.regs);
    var ram = s.ram;
    var cached = -1;
    var page = beginCell().endCell().beginParse();
    var dt = -1;
    var dirty = false;
    var dp = page;
    var altTag=-1;
    var altPage=page;
    var altDirty=false;
    while (left > 0 && (!limited || gasNow() < 865000)) {
        // Match mini-rv32ima -plt 20: timer time is sampled at the
        // beginning of every 1024 guest instructions, never per TVM call.
        val tick = finish - left;

        if (((tick - dev.phase) & 1023) == 0) {
            if (
                clk.cmp != 0 && (clk.mie & 128) != 0 && (s.csr & 8) != 0 &&
                (tick + dev.idle) / 20 > clk.cmp
            ) {
                clk.cause = 0x80000007;
                clk.tval = 0;
                clk.epc = pc;
                clk.interrupts += 1;
                clk.entered = tick;
                s.csr = (dev.mode << 11) | 128;
                dev.mode = 3;
                pc = clk.mtvec;
            }
        }
        val index = pc - 0x80000000;
        val tag = index / 120;
        if (tag != cached) {
            page = ((tag == dt) & dirty) ? dp : (((tag==altTag)&altDirty) ? altPage : readPage(ram, tag));
            cached = tag;
        }
        var ip = page;
        ip.skipBits((index % 120) * 8);
        val w = ip.loadUint(32);
        val op = w & 127;
        val d = (w >> 7) & 31;
        val f = (w >> 12) & 7;
        val i = (w >> 15) & 31;
        val j = (w >> 20) & 31;
        val a = r.get(i);
        var next = pc + 4;
        var out = 0;
        var wr = true;

        if ((w & 0x707f) == 0x13) {
            val k = ((w >> 20) ^ 2048) - 2048;
            out = a + k;
        } else if (((op & 95) == 3) | (op == 47)) {
            val offset = op == 35 ? ((w >> 20) & 4064) | d : (op == 3 ? w >> 20 : 0);
            val addr = (a + ((offset ^ 2048) - 2048)) & 0xffffffff;
            val base = addr & ~3;
            if (addr >= 0x80000000 && addr < 0x81000000) {
                val ix = base - 0x80000000;
                val pt = ix / 120;
                if ((op != 3) & (pt == cached)) {
                    cached = -1;
                }
                if (pt != dt) {
                    val oldTag=dt;
                    val oldPage=dp;
                    val oldDirty=dirty;
                    if(pt==altTag){
                        dt=altTag; dp=altPage; dirty=altDirty;
                    } else {
                        if(altDirty){flushPage(mutate ram,altTag,altPage);}
                        dt=pt; dp=readPage(ram,pt); dirty=false;
                    }
                    altTag=oldTag; altPage=oldPage; altDirty=oldDirty;
                }
                val bit = (ix % 120) * 8;
                var rest = dp;
                val prefix = rest.loadBits(bit);
                val word = rest.loadUint(32);
                if ((f == 2) & (op != 47)) {
                    assert (addr == base) throw 113;
                    if (op == 3) {
                        out = word;
                    } else {
                        wr = false;
                        val v = r.get(j);
                        if (v != word) {
                            dp = beginCell()
                                .storeSlice(prefix)
                                .storeUint(v, 32)
                                .storeSlice(rest)
                                .endCell()
                                .beginParse();
                            dirty = true;
                        }
                    }
                } else {
                    val shift = (addr & 3) * 8;
                    val width = 8 << (f & 3);
                    assert (width <= 32 && (shift % width) == 0) throw 113;
                    val mask = (1 << width) - 1;
                    val part = (word >> shift) & mask;
                    if (op == 3) {
                        out = f < 4 ? sx(part, width) : part;
                    } else if (op == 35) {
                        wr = false;
                        val v = (word & ~(mask << shift)) | ((r.get(j) & mask) << shift);
                        if (v != word) {
                            dp = beginCell()
                                .storeSlice(prefix)
                                .storeUint(v, 32)
                                .storeSlice(rest)
                                .endCell()
                                .beginParse();
                            dirty = true;
                        }
                    } else {
                        val kind = w >> 27;
                        val v = r.get(j);
                        out = word;
                        if (kind == 2) {
                            dev.reserved = addr;
                        } else if (kind == 3) {
                            out = dev.reserved == addr ? 0 : 1;
                            if (out == 0) {
                                dp = beginCell()
                                    .storeSlice(prefix)
                                    .storeUint(v, 32)
                                    .storeSlice(rest)
                                    .endCell()
                                    .beginParse();
                                dirty = true;
                            }
                            dev.reserved = 0;
                        } else {
                            var result = 0;
                            if (kind == 0) {
                                result = word + v;
                            } else if (kind == 1) {
                                result = v;
                            } else if (kind == 4) {
                                result = word ^ v;
                            } else if (kind == 8) {
                                result = word | v;
                            } else if (kind == 12) {
                                result = word & v;
                            } else if (kind == 16) {
                                result = min(sx(word, 32), sx(v, 32));
                            } else if (kind == 20) {
                                result = max(sx(word, 32), sx(v, 32));
                            } else if (kind == 24) {
                                result = min(word, v);
                            } else {
                                assert (kind == 28) throw 125;
                                result = max(word, v);
                            }
                            dp = beginCell()
                                .storeSlice(prefix)
                                .storeUint(result & 0xffffffff, 32)
                                .storeSlice(rest)
                                .endCell()
                                .beginParse();
                            dirty = true;
                        }
                    }
                }
            } else {
                val shift = (addr & 3) * 8;
                val width = 8 << (f & 3);
                assert (width <= 32 && (shift % width) == 0) throw 113;
                if (addr >= 0x11000000 && addr <= 0x1100bffc) {
                    assert (width == 32) throw 171;
                    wr = op == 3;
                    if (wr) {
                        assert (addr == 0x1100bff8 || addr == 0x1100bffc) throw 172;
                        val now = (tick + dev.idle - ((tick - dev.phase) & 1023)) / 20;
                        out = addr == 0x1100bff8 ? now : now >> 32;
                    } else {
                        assert (op == 35) throw 173;
                        val v = r.get(j);
                        if (addr == 0x11004000) {
                            clk.cmp = (clk.cmp & ~0xffffffff) | v;
                        } else if (addr == 0x11004004) {
                            clk.cmp = (v << 32) | (clk.cmp & 0xffffffff);
                        } else {
                            assert (addr == 0x11000000 && v == 0) throw 174;
                        }
                    }
                } else if (addr >= 0x10000000 && addr < 0x10000008) {
                    wr = op == 3;
                    if (wr) {
                        var keys = dev.keys.beginParse();
                        val pending = dev.rx * 8 < keys.remainingBitsCount();
                        out = addr == 0x10000005 ? (pending ? 97 : 96) : 0;
                        if (addr == 0x10000000 && pending) {
                            keys.skipBits(dev.rx * 8);
                            out = keys.loadUint(8);
                            dev.rx += 1;
                        }
                    } else if (addr == 0x10000000) {
                        assert (dev.bytesWritten < 4096) throw 153;
                        dev.output.set(dev.bytesWritten, r.get(j) & 255);
                        dev.bytesWritten += 1;
                        dev.tail = ((dev.tail << 8) | (r.get(j) & 255)) & 0xffffffff;
                        if (
                            dev.tail == 0x7e202320 &&
                            dev.rx * 8 == dev.keys.beginParse().remainingBitsCount()
                        ) {
                            s.waiting = true;
                        }
                    }
                } else {
                    throw 114;
                }
            }
        } else if (op == 0x63) {
            wr = false;
            val b = r.get(j);
            val off = (-(w >> 31) << 12) | ((w & 128) << 4) | ((w >> 20) & 2016) | ((w >> 7) & 30);
            assert ((f >> 1) != 1) throw 112;
            val cmp = f < 2 ? a == b : (f < 6 ? (a ^ 2147483648) < (b ^ 2147483648) : a < b);
            if (cmp != ((f & 1) != 0)) {
                next = pc + off;

                if(w==0x40e1463 && pc==0x800e997c && next==0x800e99c4
                   && left>50 && ((tick-dev.phase)&1023)<= 973
                   && (!limited || gasNow()<600000)){
                    val staged=tryLoad50(r,ram,dt,dp,altTag,altPage);
                    if(staged!=null){
                        r=staged!;
                        next=0x800e9a8c;
                        left-=50;
                    }
                }


 // Automatically translated LW/SW copy at 0x8016d5a8
 if(pc==2148980272 && next==2148980136 && left>35){
   val srcPos=r.get(11)-0x80000000;
   val dstPos=r.get(31)-0x80000000;
   val stop=r.get(13)-0x80000000;
   val room=min(left-1,1023-((tick-dev.phase)&1023));
   val cap=limited ? min(16,max(0,(810000-gasNow())/45000)) : 32;
   val rounds=min(cap,min(room/35,(stop-srcPos+63)/64));
   val amount=rounds*64;
   if(rounds>=1 && srcPos>=0 && dstPos>=0 && ((srcPos|dstPos)&3)==0 &&
      max(srcPos,dstPos)+amount<=16777216 &&
      abs(srcPos-dstPos)>=amount &&
      (dstPos+amount<=1496488 || dstPos>=1496628)){
      if(altDirty){flushPage(mutate ram,altTag,altPage);altDirty=false;}
                altTag=-1;
                if(dirty){flushPage(mutate ram,dt,dp);dirty=false;}
      dt=-1;
      var copyCode12470=readPage(ram,12470);copyCode12470.skipBits(704);var copyCode12471=readPage(ram,12471);copyCode12471.skipBits(0);
      if(copyCode12470.loadUint(256)==0x0005a7030045a7830085a80300c5a8830105a2830145a3030185a38301c5ae03 && copyCode12471.loadUint(256)==0x0205ae830245af0300efa02300ffa223010fa423011fa623005fa823006faa23 && copyCode12471.loadUint(256)==0x007fac2301cfae2303dfa02303efa2230285a70302c5a7830305a8030345a883 && copyCode12471.loadUint(256)==0x0385a28303c5a3030405859302efa42302ffa623030fa823031faa23025fac23 && copyCode12471.loadUint(96)==0x026fae23040f8f93f6d5ece3){
        val copyTail=copyRange(ram,srcPos+amount-64,64);
        var copied=0;
        while(copied<amount){
          val pos=dstPos+copied;
          val count=min(amount-copied,120-pos%120);
          val replacement=copyRange(ram,srcPos+copied,count);
          var old=readPage(ram,pos/120);
          val prefix=old.loadBits((pos%120)*8);
          if(!equalBits(old.loadBits(count*8),replacement)){
            val fresh=beginCell().storeSlice(prefix).storeSlice(replacement).storeSlice(old).endCell().beginParse();
            flushPage(mutate ram,pos/120,fresh);
          }
          copied+=count;
        }
        var copyReg5=copyTail; copyReg5.skipBits(448); r.set(copyReg5.loadUint(32),5);
var copyReg6=copyTail; copyReg6.skipBits(480); r.set(copyReg6.loadUint(32),6);
var copyReg7=copyTail; copyReg7.skipBits(192); r.set(copyReg7.loadUint(32),7);
var copyReg14=copyTail; copyReg14.skipBits(320); r.set(copyReg14.loadUint(32),14);
var copyReg15=copyTail; copyReg15.skipBits(352); r.set(copyReg15.loadUint(32),15);
var copyReg16=copyTail; copyReg16.skipBits(384); r.set(copyReg16.loadUint(32),16);
var copyReg17=copyTail; copyReg17.skipBits(416); r.set(copyReg17.loadUint(32),17);
var copyReg28=copyTail; copyReg28.skipBits(224); r.set(copyReg28.loadUint(32),28);
var copyReg29=copyTail; copyReg29.skipBits(256); r.set(copyReg29.loadUint(32),29);
var copyReg30=copyTail; copyReg30.skipBits(288); r.set(copyReg30.loadUint(32),30);
        r.set(0x80000000+srcPos+amount,11);
        r.set(0x80000000+dstPos+amount,31);
        left-=amount/64*35;
        if(srcPos+amount>=stop){next=2148980276;}
        cached=-1;
      }
   }
 }


 // Automatically translated SW / ADDI / BLTU at 0x8016d8a8
 if(pc==2148981036 && next==2148980904 && left>34){
   val pos=r.get(5)-0x80000000;
   val stop=r.get(13)-0x80000000;
   val room=min(left-1,1023-((tick-dev.phase)&1023));
   val cap=limited ? max(1,(840000-gasNow())/40000) : 32;
   val rounds=min(cap,min(room/34,(stop-pos+127)/128));
   val finishAt=pos+rounds*128;
   if(rounds>0 && pos>=0 && (pos&3)==0 && finishAt<=16777216 && (finishAt<=1497256 || pos>=1497392)){
    if(altDirty){flushPage(mutate ram,altTag,altPage);altDirty=false;}
                altTag=-1;
                if(dirty){flushPage(mutate ram,dt,dp);dirty=false;}
    dt=-1;
    var frontCode=readPage(ram,tag-1).getLastBits(832);
    var backCode=page;
    if(frontCode.loadUint(256)==0x00b2a02300b2a22300b2a42300b2a62300b2a82300b2aa2300b2ac2300b2ae23 && frontCode.loadUint(256)==0x02b2a02302b2a22302b2a42302b2a62302b2a82302b2aa2302b2ac2302b2ae23 && frontCode.loadUint(256)==0x04b2a02304b2a22304b2a42304b2a62304b2a82304b2aa2304b2ac2304b2ae23 && frontCode.loadUint(64)==0x06b2a02306b2a223 && backCode.loadUint(256)==0x06b2a42306b2a62306b2a82306b2aa2306b2ac2306b2ae2308028293f6d2eee3){
     val value=r.get(11);
     var fill=zeroPage();
     if(value!=0){
      val x=value*1461501637671185285203851458712368708759249223681;
      fill=beginCell().storeUint(x,192).storeUint(x,192).storeUint(x,192).storeUint(x,192).storeUint(x,192).endCell().beginParse();
     }
     var dest=pos;
     while(dest<finishAt){
      val count=min(finishAt-dest,120-dest%120);
      var p=readPage(ram,dest/120);
      val prefix=p.loadBits((dest%120)*8);
      val replacement=fill.preloadBits(count*8);
      if(!equalBits(p.loadBits(count*8),replacement)){
       val pageData=beginCell().storeSlice(prefix).storeSlice(replacement).storeSlice(p).endCell().beginParse();
       flushPage(mutate ram,dest/120,pageData);
      }
      dest+=count;
     }
     r.set(0x80000000+finishAt,5);
     left-=rounds*34;
     if(finishAt>=stop){next=2148981040;}
     cached=-1;
    }
   }
 }

                if (
                    next == 0x800000b0 && pc == 0x800000b8 && left >= 4 &&
                    page.getLastBits(512).preloadUint(96) == 0x0006a02300468693fee6cce3
                ) {
                    val pos = r.get(13) - 0x80000000;
                    val end = r.get(14) - 0x80000000;
                    if (pos >= 0 && pos < end && end <= 16777216 && ((pos | end) & 3) == 0) {
                        val block = pos / 51000;
                        val ms = ram.get(block);
                        var until = (block + 1) * 51000;
                        var empty = !ms.isFound;
                        if (!empty) {
                            empty = !Block
                                .fromCell(ms.loadValue())
                                .pages
                                .get((pos / 2040) % 25)
                                .isFound;
                            until = (pos / 2040 + 1) * 2040;
                        }
                        if (empty && (!dirty || dt / 425 != block) && (!altDirty || altTag/425!=block)) {
                            var count = min((left - 1) / 3, (min(until, end) - pos) / 4);
                            if (clk.cmp != 0) {
                                count = min(count, (1023 - ((tick - dev.phase) & 1023)) / 3);
                            }
                            if (count > 0) {
                                r.set(r.get(13) + 4 * count, 13);
                                left -= 3 * count;
                                if (r.get(13) == r.get(14)) {
                                    next += 12;
                                }
                            }
                        }
                    }
                }

            }
        } else if ((op & 95) == 0x13) {
            val b = op == 0x13 ? sx(w >> 20, 12) & 0xffffffff : r.get(j);
            val mode = w >> 25;
            if (op == 0x33 && mode == 1) {
                if (f == 0) {
                    out = a * b;
                } else if (f == 1) {
                    out = (sx(a, 32) * sx(b, 32)) >> 32;
                } else if (f == 2) {
                    out = (sx(a, 32) * b) >> 32;
                } else if (f == 3) {
                    out = (a * b) >> 32;
                } else if (f == 5) {
                    out = b == 0 ? 0xffffffff : a / b;
                } else if (f == 6) {
                    val x = sx(a, 32);
                    val y = sx(b, 32);
                    out = y == 0 ? x : (abs(x) % abs(y)) * (x < 0 ? -1 : 1);
                } else if (f == 7) {
                    out = b == 0 ? a : a % b;
                } else {
                    assert (f == 4) throw 133;
                    val x = sx(a, 32);
                    val y = sx(b, 32);
                    out = y == 0 ? -1 : (abs(x) / abs(y)) * ((x < 0) != (y < 0) ? -1 : 1);
                }
            } else if (f == 0) {
                out = mode == 32 ? a - b : a + b;
            } else if (f == 1) {
                out = a << (b & 31);
            } else if (f == 2) {
                out = (a ^ 2147483648) < (b ^ 2147483648) ? 1 : 0;
            } else if (f == 3) {
                out = a < b ? 1 : 0;
            } else if (f == 4) {
                out = a ^ b;
            } else if (f == 5) {
                out = (mode == 32 ? sx(a, 32) : a) >> (b & 31);
            } else if (f == 6) {
                out = a | b;
            } else {
                out = a & b;
            }
        } else if (op == 0x6f) {
            out = next;
            next = pc +
                sx(
                    (w & 0xff000) | ((w >> 20) & 2046) | (((w >> 20) & 1) << 11) |
                        ((w >> 31) << 20),
                    21,
                );

            if(d==1 && (next==0x8014e438 || next==0x8014e4f4)){

        // Validated RV32 stack-frame prologue at 0x8014e438.
        if(next==0x8014e438 && left>13 &&
            ((tick-dev.phase)&1023)+13<=1023 && (!limited || gasNow()<760000)){
            val frameSp=r.get(2)-32;
            val dest=frameSp-0x80000000+4;
            val stop=dest+28;
            if(frameSp>=0x80000000 && (dest&3)==0 && stop<=16777216 &&
                (stop<=1369144 || dest>=1369196)){
                if(altDirty){flushPage(mutate ram,altTag,altPage);altDirty=false;}
                altTag=-1;
                if(dirty){flushPage(mutate ram,dt,dp);dirty=false;}
                dt=-1;
                var codeProof11409=readPage(ram,11409); codeProof11409.skipBits(512);
                if(codeProof11409.loadUint(256)==0xfe01011300812c2300912a2301212823013126230141242300112e2301512223 && codeProof11409.loadUint(160)==0x0201041300050493008505130005899300060913){
                    var stackNew=beginCell().storeUint(r.get(21),32).storeUint(r.get(20),32).storeUint(r.get(19),32).storeUint(r.get(18),32).storeUint(r.get(9),32).storeUint(r.get(8),32).storeUint(out,32).endCell().beginParse();
                    var ptr=dest;
                    while(ptr<stop){
                        val count=min(stop-ptr,120-ptr%120);
                        var old=readPage(ram,ptr/120);
                        val front=old.loadBits((ptr%120)*8);
                        val part=stackNew.loadBits(count*8);
                        if(!equalBits(old.loadBits(count*8),part)){
                            val fresh=beginCell().storeSlice(front).storeSlice(part).storeSlice(old).endCell().beginParse();
                            flushPage(mutate ram,ptr/120,fresh);
                        }
                        ptr+=count;
                    }
                    next=0x8014e46c;
                    r.set(frameSp,2);
                    r.set((r.get(2)+(32))&0xffffffff,8);
                    r.set((r.get(10)+(0))&0xffffffff,9);
                    r.set((r.get(10)+(8))&0xffffffff,10);
                    r.set((r.get(11)+(0))&0xffffffff,19);
                    r.set((r.get(12)+(0))&0xffffffff,18);
                    left-=13;
                    cached=-1;
                }
            }
        }

        // Validated RV32 stack-frame prologue at 0x8014e4f4.
        if(next==0x8014e4f4 && left>13 &&
            ((tick-dev.phase)&1023)+13<=1023 && (!limited || gasNow()<760000)){
            val frameSp=r.get(2)-48;
            val dest=frameSp-0x80000000+12;
            val stop=dest+36;
            if(frameSp>=0x80000000 && (dest&3)==0 && stop<=16777216 &&
                (stop<=1369332 || dest>=1369384)){
                if(altDirty){flushPage(mutate ram,altTag,altPage);altDirty=false;}
                altTag=-1;
                if(dirty){flushPage(mutate ram,dt,dp);dirty=false;}
                dt=-1;
                var codeProof11411=readPage(ram,11411); codeProof11411.skipBits(96);
                if(codeProof11411.loadUint(256)==0xfd010113028124230321202301312e2301512a23021126230291222301412c23 && codeProof11411.loadUint(160)==0x016128230171262303010413ff80079300060a93){
                    var stackNew=beginCell().storeUint(r.get(23),32).storeUint(r.get(22),32).storeUint(r.get(21),32).storeUint(r.get(20),32).storeUint(r.get(19),32).storeUint(r.get(18),32).storeUint(r.get(9),32).storeUint(r.get(8),32).storeUint(out,32).endCell().beginParse();
                    var ptr=dest;
                    while(ptr<stop){
                        val count=min(stop-ptr,120-ptr%120);
                        var old=readPage(ram,ptr/120);
                        val front=old.loadBits((ptr%120)*8);
                        val part=stackNew.loadBits(count*8);
                        if(!equalBits(old.loadBits(count*8),part)){
                            val fresh=beginCell().storeSlice(front).storeSlice(part).storeSlice(old).endCell().beginParse();
                            flushPage(mutate ram,ptr/120,fresh);
                        }
                        ptr+=count;
                    }
                    next=0x8014e528;
                    r.set(frameSp,2);
                    r.set((r.get(2)+(48))&0xffffffff,8);
                    r.set((r.get(0)+(-8))&0xffffffff,15);
                    r.set((r.get(12)+(0))&0xffffffff,21);
                    left-=13;
                    cached=-1;
                }
            }
        }
            }
            // JAL ra -> aligned big-endian read. Validate both code pages first.
            if(next==0x8014e178 && d==1 && left>=17 && ((tick-dev.phase)&1023)<=1007){
             val src=r.get(10)-0x80000000;
             val slot=r.get(2)-0x80000004;
             if(src>=0 && src<=16777212 && slot>=0 && slot<=16777212 && ((src|slot)&3)==0 && (slot<0x14e178 || slot>=0x14e1b8)){
               if(altDirty){flushPage(mutate ram,altTag,altPage);altDirty=false;}
                altTag=-1;
                if(dirty){flushPage(mutate ram,dt,dp);dirty=false;}
               dt=-1;
               var entry=readPage(ram,0x14e178/120).getLastBits(320);
               if(entry.loadUint(256)==0xff0101130081262301010413000547830015470300c124030187979301071713 && entry.loadUint(64)==0x00e7e7b300354703 && readPage(ram,0x14e178/120+1).preloadUint(192)==0x0025450300e7e7b30085151300a7e5330101011300008067){
                 var saved=readPage(ram,slot/120);
                 val head=saved.loadBits((slot%120)*8);
                 if(saved.loadUint(32)!=r.get(8)){
                   val change=beginCell().storeSlice(head).storeUint(r.get(8),32).storeSlice(saved).endCell().beginParse();
                   flushPage(mutate ram,slot/120,change);
                   cached=-1;
                 }
                 var input=readPage(ram,src/120);input.skipBits((src%120)*8);
                 val raw=input.loadUint(32);
                 val high=raw>>24;
                 val part=((raw&255)<<24)|((raw&65280)<<8)|high;
                 r.set(high,14);r.set(part,15);r.set(part|((raw>>8)&65280),10);
                 next=out;left-=16;
               }
             }
            }
        } else if ((w & 0x707f) == 0x67) {
            out = next;
            next = (a + ((w >> 20) ^ 2048) - 2048) & ~1;
        } else if ((op & 95) == 0x17) {
            out = (w & 0xfffff000) + (op == 0x17 ? pc : 0);
        } else if (w == 0x73) {
            clk.cause = dev.mode == 0 ? 8 : 11;
            clk.tval = pc;
            clk.epc = pc;
            s.csr = ((s.csr & 8) << 4) | (dev.mode << 11);
            dev.mode = 3;
            next = clk.mtvec;
            wr = false;
            dev.phase = (tick + 1) & 1023;
        } else if (w == 0x10500073) {
            assert (clk.cmp != 0 && (clk.mie & 128) != 0) throw 176;
            s.csr |= 8;
            dev.phase = (tick + 1) & 1023;
            val delta = (clk.cmp + 1) * 20 - (tick + 1 + dev.idle);
            dev.idle += max(1, (delta + 1023) / 1024) * 1024;
            wr = false;
        } else if (w == 0x30200073) {
            // M-mode return, matching the machine-mode-only reference boot.
            val returnMode = (s.csr >> 11) & 3;
            next = clk.epc;
            s.csr = (dev.mode << 11) | 128 | ((s.csr & 128) >> 4);
            dev.mode = returnMode;
            clk.returns += 1;
            clk.returned = tick + 1;
            wr = false;
        } else if (op == 115 && (f & 3) != 0) {
            val id = w >> 20;
            if (id == 0x300) {
                out = s.csr;
            } else if (id == 0x304) {
                out = clk.mie;
            } else if (id == 0x305) {
                out = clk.mtvec;
            } else if (id == 0x340) {
                out = clk.scratch;
            } else if (id == 0x341) {
                out = clk.epc;
            } else if (id == 0x342) {
                out = clk.cause;
            } else if (id == 0x343) {
                out = clk.tval;
            } else if (id >= 0xf11 && id <= 0xf13) {
                assert (f == 2 && i == 0) throw 117;
                out = id == 0xf11 ? 0xff0ff0ff : 0;
            } else {
                assert (
                    id == 0xf14 || ((id == 0x3a0 || id == 0x3b0) && d == 0 && f == 1) ||
                    (id == 0x344 && d == 0 && a == 0)
                ) throw 117;
            }
            val b = f >= 4 ? i : a;
            val nv = (f & 3) == 1 ? b : ((f & 3) == 2 ? out | b : out & ~b);
            if (id == 0x300) {
                s.csr = nv;
            } else if (id == 0x304) {
                clk.mie = nv;
            } else if (id == 0x305) {
                clk.mtvec = nv;
            } else if (id == 0x340) {
                clk.scratch = nv;
            } else if (id == 0x341) {
                clk.epc = nv;
            } else if (id == 0x342) {
                clk.cause = nv;
            } else if (id == 0x343) {
                clk.tval = nv;
            }
        } else {
            assert (op == 15) throw 115;
            wr = false;
        }
        if (wr & (d != 0)) {
            r.set(out & 0xffffffff, d);
        }
        assert ((next & 3) == 0) throw 116;
        pc = next & 0xffffffff;
        left -= 1;
        if (s.waiting) {
            break;
        }
    }
    if (dirty) {
        flushPage(mutate ram, dt, dp);
    }
    if(altDirty){flushPage(mutate ram,altTag,altPage);}
    s.clock = clk;
    s.dev = dev.toCell();
    s.steps += msg.budget - left;
    s.pc = pc;
    s.regs = packRegs(r);
    s.ram = ram;
}

get fun snapshot(): cell {
    return contract.getData();
}

get fun progress(): int {
    return Storage.fromCell(contract.getData()).steps;
}

get fun output(): cell {
    return Storage.fromCell(contract.getData()).dev;
}

get fun waiting(): bool {
    return Storage.fromCell(contract.getData()).waiting;
}

get fun memoryHash(): int {
    return Storage.fromCell(contract.getData()).ram.toCell().hash();
}

get fun loaded16(bank:int):int {
    assert(bank==0||bank==1) throw 381;
    val s=Storage.fromCell(contract.getData());
    if(s.sealed){return -1;}
    var mask=0;var e=s.ram.findFirst();
    while(e.isFound){
       val k=e.getKey()-bank*165;
       if(k>=0&&k<165){mask|=1<<k;}
       e=s.ram.iterateNext(e);
    }
    return mask;
}
fun equalBits(a: slice, b: slice): bool
    asm "SDEQ"

fun copyRange(ram: map<uint24, cell>, pos: int, count: int): slice {
    var page = readPage(ram, pos / 120);
    val offset = pos % 120;
    page.skipBits(offset * 8);
    if (offset + count <= 120) {
        return page.preloadBits(count * 8);
    }
    val suffix = readPage(ram, pos / 120 + 1).preloadBits((offset + count - 120) * 8);
    return beginCell().storeSlice(page).storeSlice(suffix).endCell().beginParse();
}

// Guarded CRC-style lookup block from unchanged RV32 kernel. No guest RAM writes.
fun tryLoad50(regs: array<int>, ram: map<uint24, cell>, dt: int, dp: slice, altTag: int, altPage: slice): array<int>? {
    var proof7973=7973==dt ? dp : (7973==altTag ? altPage : readPage(ram,7973));
    proof7973.skipBits(864);
    var proof7974=7974==dt ? dp : (7974==altTag ? altPage : readPage(ram,7974));
    proof7974.skipBits(0);
    var proof7975=7975==dt ? dp : (7975==altTag ? altPage : readPage(ram,7975));
    proof7975.skipBits(0);
    if(!(proof7973.loadUint(96)==0x0048a783fffe0e1300888893 && proof7974.loadUint(256)==0x00f545330ff5779301855f1300279793002f1f1300f687b301e68f3300fe87b3 && proof7974.loadUint(256)==0x01e30f330008a703000f2f03c007a78301e7c7b301875f13002f1f1301e68f33 && proof7974.loadUint(256)==0x000f2f0301e7c7b30ff77f13002f1f1301e68f3301e30f33c00f2f0301e7c7b3 && proof7974.loadUint(192)==0x00655f133fcf7f1300e5551301e68f333fc5751301ee8f33 && proof7975.loadUint(256)==0x00a68533800f2f0300a305334005250301e7c7b300a7c7b3006755133fc57513 && proof7975.loadUint(256)==0x00a6853300a305338005250300e757133fc7771300e6873300a7c7b340072503 && proof7975.loadUint(32)==0x00a7c533)){return null;}
    var lastTag=-1;
    var lastPage=dp;
    var x6=regs.get(6);
    var x10=regs.get(10);
    var x13=regs.get(13);
    var x14=regs.get(14);
    var x15=regs.get(15);
    var x17=regs.get(17);
    var x28=regs.get(28);
    var x29=regs.get(29);
    var x30=regs.get(30);

    val adr0=((x17+(4))&0xffffffff)-0x80000000;
    if(adr0<0 || adr0>16777212 || (adr0&3)!=0){return null;}
    val tag0=adr0/120;
    if(tag0!=lastTag){
        lastPage=tag0==dt ? dp : (tag0==altTag ? altPage : readPage(ram,tag0));
        lastTag=tag0;
    }
    var word0=lastPage;
    word0.skipBits((adr0%120)*8);
    x15=word0.loadUint(32);
    x28=(x28+(-1))&0xffffffff;
    x17=(x17+(8))&0xffffffff;
    x10=(x10^x15)&0xffffffff;
    x15=(x10&(255))&0xffffffff;
    x30=(x10>>24)&0xffffffff;
    x15=(x15<<2)&0xffffffff;
    x30=(x30<<2)&0xffffffff;
    x15=(x13+x15)&0xffffffff;
    x30=(x13+x30)&0xffffffff;
    x15=(x29+x15)&0xffffffff;
    x30=(x6+x30)&0xffffffff;

    val adr12=((x17+(0))&0xffffffff)-0x80000000;
    if(adr12<0 || adr12>16777212 || (adr12&3)!=0){return null;}
    val tag12=adr12/120;
    if(tag12!=lastTag){
        lastPage=tag12==dt ? dp : (tag12==altTag ? altPage : readPage(ram,tag12));
        lastTag=tag12;
    }
    var word12=lastPage;
    word12.skipBits((adr12%120)*8);
    x14=word12.loadUint(32);

    val adr13=((x30+(0))&0xffffffff)-0x80000000;
    if(adr13<0 || adr13>16777212 || (adr13&3)!=0){return null;}
    val tag13=adr13/120;
    if(tag13!=lastTag){
        lastPage=tag13==dt ? dp : (tag13==altTag ? altPage : readPage(ram,tag13));
        lastTag=tag13;
    }
    var word13=lastPage;
    word13.skipBits((adr13%120)*8);
    x30=word13.loadUint(32);

    val adr14=((x15+(-1024))&0xffffffff)-0x80000000;
    if(adr14<0 || adr14>16777212 || (adr14&3)!=0){return null;}
    val tag14=adr14/120;
    if(tag14!=lastTag){
        lastPage=tag14==dt ? dp : (tag14==altTag ? altPage : readPage(ram,tag14));
        lastTag=tag14;
    }
    var word14=lastPage;
    word14.skipBits((adr14%120)*8);
    x15=word14.loadUint(32);
    x15=(x15^x30)&0xffffffff;
    x30=(x14>>24)&0xffffffff;
    x30=(x30<<2)&0xffffffff;
    x30=(x13+x30)&0xffffffff;

    val adr19=((x30+(0))&0xffffffff)-0x80000000;
    if(adr19<0 || adr19>16777212 || (adr19&3)!=0){return null;}
    val tag19=adr19/120;
    if(tag19!=lastTag){
        lastPage=tag19==dt ? dp : (tag19==altTag ? altPage : readPage(ram,tag19));
        lastTag=tag19;
    }
    var word19=lastPage;
    word19.skipBits((adr19%120)*8);
    x30=word19.loadUint(32);
    x15=(x15^x30)&0xffffffff;
    x30=(x14&(255))&0xffffffff;
    x30=(x30<<2)&0xffffffff;
    x30=(x13+x30)&0xffffffff;
    x30=(x6+x30)&0xffffffff;

    val adr25=((x30+(-1024))&0xffffffff)-0x80000000;
    if(adr25<0 || adr25>16777212 || (adr25&3)!=0){return null;}
    val tag25=adr25/120;
    if(tag25!=lastTag){
        lastPage=tag25==dt ? dp : (tag25==altTag ? altPage : readPage(ram,tag25));
        lastTag=tag25;
    }
    var word25=lastPage;
    word25.skipBits((adr25%120)*8);
    x30=word25.loadUint(32);
    x15=(x15^x30)&0xffffffff;
    x30=(x10>>6)&0xffffffff;
    x30=(x30&(1020))&0xffffffff;
    x10=(x10>>14)&0xffffffff;
    x30=(x13+x30)&0xffffffff;
    x10=(x10&(1020))&0xffffffff;
    x30=(x29+x30)&0xffffffff;
    x10=(x13+x10)&0xffffffff;

    val adr34=((x30+(-2048))&0xffffffff)-0x80000000;
    if(adr34<0 || adr34>16777212 || (adr34&3)!=0){return null;}
    val tag34=adr34/120;
    if(tag34!=lastTag){
        lastPage=tag34==dt ? dp : (tag34==altTag ? altPage : readPage(ram,tag34));
        lastTag=tag34;
    }
    var word34=lastPage;
    word34.skipBits((adr34%120)*8);
    x30=word34.loadUint(32);
    x10=(x6+x10)&0xffffffff;

    val adr36=((x10+(1024))&0xffffffff)-0x80000000;
    if(adr36<0 || adr36>16777212 || (adr36&3)!=0){return null;}
    val tag36=adr36/120;
    if(tag36!=lastTag){
        lastPage=tag36==dt ? dp : (tag36==altTag ? altPage : readPage(ram,tag36));
        lastTag=tag36;
    }
    var word36=lastPage;
    word36.skipBits((adr36%120)*8);
    x10=word36.loadUint(32);
    x15=(x15^x30)&0xffffffff;
    x15=(x15^x10)&0xffffffff;
    x10=(x14>>6)&0xffffffff;
    x10=(x10&(1020))&0xffffffff;
    x10=(x13+x10)&0xffffffff;
    x10=(x6+x10)&0xffffffff;

    val adr43=((x10+(-2048))&0xffffffff)-0x80000000;
    if(adr43<0 || adr43>16777212 || (adr43&3)!=0){return null;}
    val tag43=adr43/120;
    if(tag43!=lastTag){
        lastPage=tag43==dt ? dp : (tag43==altTag ? altPage : readPage(ram,tag43));
        lastTag=tag43;
    }
    var word43=lastPage;
    word43.skipBits((adr43%120)*8);
    x10=word43.loadUint(32);
    x14=(x14>>14)&0xffffffff;
    x14=(x14&(1020))&0xffffffff;
    x14=(x13+x14)&0xffffffff;
    x15=(x15^x10)&0xffffffff;

    val adr48=((x14+(1024))&0xffffffff)-0x80000000;
    if(adr48<0 || adr48>16777212 || (adr48&3)!=0){return null;}
    val tag48=adr48/120;
    if(tag48!=lastTag){
        lastPage=tag48==dt ? dp : (tag48==altTag ? altPage : readPage(ram,tag48));
        lastTag=tag48;
    }
    var word48=lastPage;
    word48.skipBits((adr48%120)*8);
    x10=word48.loadUint(32);
    x10=(x15^x10)&0xffffffff;
    regs.set(x10,10);
    regs.set(x14,14);
    regs.set(x15,15);
    regs.set(x17,17);
    regs.set(x28,28);
    regs.set(x30,30);
    return regs;
}
