/* Hybrid16 trusted storage layout validator. */
struct (0x4c443136) Load16 {
    key: uint24
    block: cell
}
fun loaderDepth(c:cell):int asm "CDEPTH"
fun loadLen(s:slice,bits:int,refs:int){
 assert(s.remainingBitsCount()==bits&&s.remainingRefsCount()==refs) throw 382;
}
fun loadGroup(g:cell,base:int){
 var r=g.beginParse();loadLen(r,960,4);
 var pos=0;
 repeat(17){
  var s=r;
  if(pos!=0){
   var q=selectRef(r,(pos-1)/4).beginParse();
   var k=0;
   repeat((pos-1)%4){loadLen(q,960,1);q=q.preloadRef().beginParse();k+=1;}
   loadLen(q,960,k==3?0:1);s=q;
  }
  val room=16777216-(base+pos*120);
  if(room<120){
    var tail=s.preloadBits(960);tail.skipBits(max(room,0)*8);
    var n=tail.remainingBitsCount();
    while(n>0){val k=min(240,n);assert(tail.loadUint(k)==0) throw 383;n-=k;}
  }
  pos+=1;
 }
}
fun checkBranches(c:cell?,depth:int,prefix:int,key:int):void{
 if(c==null){return;}
 var s=c!.beginParse();val mask=s.loadUint(4);
 assert(mask!=0) throw 384;
 val cnt=(mask&1)+((mask>>1)&1)+((mask>>2)&1)+((mask>>3)&1);
 loadLen(s,0,cnt);
 var i=0;
 repeat(4){
   if((mask&(8>>i))!=0){
     val n=prefix*4+i;val child=s.loadRef();
     if(depth==0){assert(n<25) throw 384;loadGroup(child,key*51000+n*2040);}
     else{checkBranches(child,depth-1,n,key);}
   }
   i+=1;
 }
}
fun validateLoad16(key:int,c:cell) {
 assert(key>=0&&key<329&&loaderDepth(c)<=18) throw 381;
 var s=c.beginParse();
 val format=s.loadUint(1);
 // Both current tagged Block variants serialize their nullable/ref root as one bit.
 val present=s.preloadUint(1);
 loadLen(s,1,present);
 if(format==1){checkBranches(CompactBlock.fromSlice(s).root,2,0,key);}
 else{
    val old=Block.fromSlice(s);
    var e=old.pages.findFirst();
    while(e.isFound){
      val i=e.getKey();assert(i<25) throw 384;
      loadGroup(e.loadValue(),key*51000+i*2040);
      e=old.pages.iterateNext(e);
    }
 }
}
