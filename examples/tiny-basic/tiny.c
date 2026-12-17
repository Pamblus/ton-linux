/* Small line-numbered BASIC subset, original demo implementation. */
static long io(long n,long a,long b,long c){register long a0 asm("a0")=a,a1 asm("a1")=b,a2 asm("a2")=c,a7 asm("a7")=n;asm volatile("ecall":"+r"(a0):"r"(a1),"r"(a2),"r"(a7):"memory");return a0;}
static int num(char **q){char *p=*q;int x=0;while(*p>='0'&&*p<='9')x=x*10+*p++-'0';*q=p;return x;}
static int val(char **q,int*v){char*p=*q;if(*p>='A'&&*p<='Z'){*q=p+1;return v[*p-'A'];}return num(q);}
static void wr(char *p,int n){io(64,1,(long)p,n);}
static void decimal(int x){char o[12];int n=12;unsigned a=x<0?-(unsigned)x:(unsigned)x;do{o[--n]=48+a%10;a/=10;}while(a);if(x<0)o[--n]='-';wr(o+n,12-n);}
__attribute__((noreturn,used)) void main0(char *name){
char s[480],*p,*line[32];int ids[32],v[26];int count=0,rc=2;
for(int i=0;i<26;i++)v[i]=0;
long f=io(56,-100,(long)name,0),n=f<0?-1:io(63,f,(long)s,479);if(f>=0)io(57,f,0,0);
if(n<=0||n>=479)goto done;
s[n]=0;p=s;
while(*p&&count<32){ids[count]=num(&p);if(*p++!=' ')goto done;line[count++]=p;while(*p&&*p!='\n')p++;if(*p)*p++=0;}
for(int pc=0,budget=180;pc<count&&budget--;){
 p=line[pc++];int target=-1;
 if(*p=='E'){rc=0;break;}                  /* END */
 if(*p=='G'){p+=5;target=num(&p);}          /* GOTO n */
 else if(*p=='I'){p+=3;int a=val(&p,v),op=*p++,b=val(&p,v);p+=6;
 if((op=='<'&&a<b)||(op=='>'&&a>b)||(op=='='&&a==b))target=num(&p);}
 else if(*p=='L'){p+=4;int k=*p++-'A';if(k<0||k>=26||*p++!='=')break;int x=val(&p,v),op=*p;if(op=='+'||op=='-'){p++;int y=val(&p,v);x=op=='+'?x+y:x-y;}v[k]=x;}
 else if(*p=='P'){p+=6;while(*p){if(*p=='"'){char*q=++p;while(*p&&*p!='"')p++;wr(q,p-q);if(*p)p++;}else if(*p==';'){p++;}else if(*p>='A'&&*p<='Z'){decimal(v[*p++-'A']);}else goto done;}char nl='\n';wr(&nl,1);}
 else break;
 if(target>=0){int i=0;while(i<count&&ids[i]!=target)i++;if(i==count)break;pc=i;}
}
done:io(93,rc,0,0);__builtin_unreachable();}
asm(".section .text.boot,\"ax\"\n.globl _start\n_start:\nlw a0,8(sp)\ntail main0\n.previous\n");
