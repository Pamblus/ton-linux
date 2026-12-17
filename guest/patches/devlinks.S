.option norvc
.option norelax
.section .text,"ax"
.align 2
.globl _start
_start:
    lw t0, 0(sp)
    addi t0,t0,2
    slli t0,t0,2
    add s5,sp,t0
    lla s1, links
    mv s2,s1
    li s3,0
1:
    lw t1, 0(s2)
    lw t2, 4(s2)
    add a0,s1,t1
    li a1,-100
    add a2,s1,t2
    li a7,36
    ecall
    bnez a0,2f
    addi s3,s3,1
    addi s2,s2,8
    li t0,4
    blt s3,t0,1b
    li a0,0
    j 3f
2:
    # Failed symlink did not change filesystem; replay the original ln -sf
    # from exactly this index onward through the installed shell.
    lla a0,sh
    lla t1,shflag
    lla t2,fallback
    lla t3,pname
    lla t4,indices
    slli s3,s3,1
    add t4,t4,s3
    addi sp,sp,-32
    sw a0,0(sp)
    sw t1,4(sp)
    sw t2,8(sp)
    sw t3,12(sp)
    sw t4,16(sp)
    sw zero,20(sp)
    mv a1,sp
    mv a2,s5
    li a7,221
    ecall
    li a0,127
3:
    li a7,93
    ecall
4:  j 4b
.align 2
links:
    .word fd-links, devfd-links
    .word in-links, devin-links
    .word out-links, devout-links
    .word err-links, deverr-links
fd:     .asciz "/proc/self/fd"
in:     .asciz "/proc/self/fd/0"
out:    .asciz "/proc/self/fd/1"
err:    .asciz "/proc/self/fd/2"
devfd:  .asciz "/dev/fd"
devin:  .asciz "/dev/stdin"
devout: .asciz "/dev/stdout"
deverr: .asciz "/dev/stderr"
sh:     .asciz "/bin/sh"
shflag: .asciz "-c"
pname:  .asciz "ton-devlinks"
indices: .asciz "0","1","2","3"
fallback:
.asciz "i=$1; for n in fd stdin stdout stderr; do case $n in fd)t=;;stdin)t=/0;;stdout)t=/1;;stderr)t=/2;;esac; if [ \"$i\" -gt 0 ]; then i=$((i-1));continue;fi;/bin/ln -sf /proc/self/fd$t /dev/$n; r=$?;done;exit \"$r\""
.align 2
