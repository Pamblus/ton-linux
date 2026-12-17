/* RV32 Linux NOMMU, no libc; only exit syscall. */
static unsigned dec2(const unsigned char *p) { return 10u*(p[0]-'0')+(p[1]-'0'); }
__attribute__((used,noreturn)) void gcd_main(const unsigned char *a,const unsigned char *b) {
    unsigned x=dec2(a), y=dec2(b);
    while(y){ unsigned z=x%y; x=y;y=z; }
    register unsigned code asm("a0")=x;
    register unsigned nr asm("a7")=93;
    asm volatile("ecall" : : "r"(code), "r"(nr) : "memory");
    __builtin_unreachable();
}
asm(".section .text.boot,\"ax\"\n"
    ".globl _start\n"
    "_start:\n"
    "lw a0,8(sp)\n"
    "lw a1,12(sp)\n"
    "tail gcd_main\n"
    ".previous\n");
