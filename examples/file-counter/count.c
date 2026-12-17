static long io(long n,long a,long b,long c,long d){register long a0 asm("a0")=a,a1 asm("a1")=b,a2 asm("a2")=c,a3 asm("a3")=d,a7 asm("a7")=n;asm volatile("ecall":"+r"(a0):"r"(a1),"r"(a2),"r"(a3),"r"(a7):"memory");return a0;}
__attribute__((noreturn,used)) void main0(char *in,char *out){
char b[32],r[4];unsigned n=0,l=0;long fd=io(56,-100,(long)in,0,0),z=-1;unsigned code=1;
if(fd>=0){while((z=io(63,fd,(long)b,32,0))>0){for(int i=0;i<z;i++){n++;l+=b[i]==10;}}io(57,fd,0,0,0);}
if(z==0&&n<=9&&l<=9){r[0]=48+n;r[1]=' ';r[2]=48+l;r[3]=10;fd=io(56,-100,(long)out,577,0644);if(fd>=0){long a=io(64,fd,(long)r,4,0);long c=io(57,fd,0,0,0);if(a==4&&c==0&&io(64,1,(long)r,4,0)==4)code=0;}}io(93,code,0,0,0);__builtin_unreachable();}
asm(".section .text.boot,\"ax\"\n.globl _start\n_start:\nlw a0,8(sp)\nlw a1,12(sp)\ntail main0\n.previous\n");
