static long io(long n,long a,long b,long c,long d){register long a0 asm("a0")=a,a1 asm("a1")=b,a2 asm("a2")=c,a3 asm("a3")=d,a7 asm("a7")=n;asm volatile("ecall":"+r"(a0):"r"(a1),"r"(a2),"r"(a3),"r"(a7):"memory");return a0;}
__attribute__((noreturn,used)) void main0(char *in,char *out){
unsigned char b[97],r[4]={0,0,0,10};long f=io(56,-100,(long)in,0,0),n=-1;unsigned rc=2;
if(f>=0){n=io(63,f,(long)b,97,0);io(57,f,0,0,0);}
if(n==96){unsigned i;for(i=0;i<24;i++){unsigned char *p=b+4*i;
if(p[0]!='+'||p[3]!='-'||!((p[1]=='+'&&p[2]=='-')||(p[1]=='-'&&p[2]=='+')))break;
r[i>>3]=(r[i>>3]<<1)|(p[1]=='-');}
if(i==24){f=io(56,-100,(long)out,577,0644);if(f>=0){long z=io(64,f,(long)r,4,0);long c=io(57,f,0,0,0);if(z==4&&c==0&&io(64,1,(long)r,4,0)==4)rc=0;}}}
io(93,rc,0,0,0);__builtin_unreachable();}
asm(".section .text.boot,\"ax\"\n.globl _start\n_start:\nlw a0,8(sp)\nlw a1,12(sp)\ntail main0\n.previous\n");
