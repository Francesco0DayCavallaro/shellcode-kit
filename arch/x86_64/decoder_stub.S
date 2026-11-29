.global _start
.hidden _start

.section .text

_start:
    call get_delta
get_delta:
    pop %rsi
    sub $decoder_start, %rsi

    mov %rsi, %rdi
    add $encoded_data, %rdi
    mov $encoded_len, %rcx

decode_loop:
    xorb $0xAA, (%rdi)
    inc %rdi
    dec %rcx
    jnz decode_loop

    jmp encoded_data

decoder_start:
    .byte 0xAA

encoded_data:
    .fill encoded_len, 1, 0xCC

encoded_len = 32