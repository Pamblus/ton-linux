/* Isolated gzip member decoder (stored, fixed, dynamic DEFLATE). Not GNU gzip. */
static long io(long n,long a,long b,long c,long d){register long a0 asm("a0")=a,a1 asm("a1")=b,a2 asm("a2")=c,a3 asm("a3")=d,a7 asm("a7")=n;asm volatile("ecall":"+r"(a0):"r"(a1),"r"(a2),"r"(a3),"r"(a7):"memory");return a0;}
typedef struct {unsigned char*p;int pos,max,bad;} Bits;
static unsigned bits(Bits*b,int n){unsigned x=0;for(int i=0;i<n;i++){int j=b->pos++;if(j>=b->max){b->bad=1;break;}x|=((b->p[j>>3]>>(j&7))&1u)<<i;}return x;}
static int sym(Bits*b){unsigned x=0;for(int i=1;i<=9;i++){x=x*2+bits(b,1);if(i==7&&x<=23)return 256+x;if(i==8){if(x>=48&&x<=191)return x-48;if(x>=192&&x<=199)return x-192+280;}if(i==9&&x>=400)return x-400+144;}return -1;}
typedef struct {unsigned short count[16],idx[288];} Huff;
static int build(Huff*h,unsigned char*l,int n){unsigned short o[16];for(int i=0;i<16;i++)h->count[i]=0;for(int i=0;i<n;i++)h->count[l[i]]++;
int left=1;o[1]=0;for(int i=1;i<=15;i++){left=2*left-h->count[i];if(left<0)return 0;if(i<15)o[i+1]=o[i]+h->count[i];}for(int i=0;i<n;i++)if(l[i])h->idx[o[l[i]]++]=i;return 1;}
static int dec(Bits*b,Huff*h){unsigned x=0,first=0,k=0;for(int i=1;i<=15;i++){x=x*2+bits(b,1);unsigned n=h->count[i];if(x>=first&&x-first<n)return h->idx[k+x-first];k+=n;first=2*(first+n);}return -1;}
static int dyn(Bits*b,Huff*h,Huff*d){unsigned char l[320],c[19];
unsigned a=bits(b,5)+257,z=bits(b,5)+1,n=bits(b,4)+4;if(a>286)return 0;
for(int i=0;i<19;i++)c[i]=0;for(unsigned i=0;i<n;i++)c[i<4?(i==3?0:i+16):(i&1?9-(i>>1):6+(i>>1))]=bits(b,3);if(!build(h,c,19))return 0;
for(unsigned i=0;i<a+z;){int s=dec(b,h);if(s<0||b->bad)return 0;if(s<16){l[i++]=s;continue;}
unsigned v=0,r;if(s==16){if(!i)return 0;v=l[i-1];r=3+bits(b,2);}else if(s==17)r=3+bits(b,3);else r=11+bits(b,7);
if(r>a+z-i||b->bad)return 0;while(r--)l[i++]=v;}
return l[256]&&build(h,l,a)&&build(d,l+a,z);}
static unsigned u32(unsigned char*p){return (unsigned)p[0]|(unsigned)p[1]<<8|(unsigned)p[2]<<16|(unsigned)p[3]<<24;}
__attribute__((noreturn,used)) void main0(char *in,char*out){
unsigned char p[256],o[512];unsigned n=0,rc=2;long f=io(56,-100,(long)in,0,0),z=-1;
if(f>=0){z=io(63,f,(long)p,256,0);io(57,f,0,0,0);}
if(z<19||z>=256||p[0]!=31||p[1]!=139||p[2]!=8||p[3]!=0)goto done;
Bits b={p+10,0,(z-18)*8,0};
Huff h,dyn_d;unsigned final;do{final=bits(&b,1);unsigned kind=bits(&b,2);
if(kind==0){b.pos=(b.pos+7)&~7;unsigned len=bits(&b,16),notlen=bits(&b,16);if((len^notlen)!=65535||len>512-n)goto done;while(len--)o[n++]=bits(&b,8);if(b.bad)goto done;continue;}
if(kind>2||(kind==2&&!dyn(&b,&h,&dyn_d)))goto done;
for(;;){int s=kind==1?sym(&b):dec(&b,&h);if(b.bad||s<0)goto done;if(s==256)break;
if(s<256){if(n==512)goto done;o[n++]=s;continue;}
if(s>285)goto done;
unsigned len=s-254;if(s>=265){if(s==285)len=258;else {int q=s-265,e=1+(q>>2);len=3+((4+(q&3))<<e)+bits(&b,e);}}
int d=0;if(kind==1){for(int j=0;j<5;j++)d=d*2+bits(&b,1);}else d=dec(&b,&dyn_d);if(d<0||d>29)goto done;
unsigned dist=d+1;if(d>=4){int e=(d>>1)-1;dist=1+((2+(d&1))<<e)+bits(&b,e);}
if(b.bad||dist>n||len>512-n)goto done;
while(len--){o[n]=o[n-dist];n++;}
}}while(!final);
if(((b.pos+7)>>3)!=z-18||u32(p+z-4)!=n)goto done;
unsigned crc=~0u;for(unsigned i=0;i<n;i++){crc^=o[i];for(int j=0;j<8;j++)crc=(crc>>1)^(0xedb88320u&(0u-(crc&1)));}
if(~crc!=u32(p+z-8))goto done;
f=io(56,-100,(long)out,577,0644);if(f>=0){long w=io(64,f,(long)o,n,0),c=io(57,f,0,0,0);if(w==n&&c==0)rc=0;}
done:io(93,rc,0,0,0);__builtin_unreachable();}
asm(".section .text.boot,\"ax\"\n.globl _start\n_start:\nlw a0,8(sp)\nlw a1,12(sp)\ntail main0\n.previous\n");
