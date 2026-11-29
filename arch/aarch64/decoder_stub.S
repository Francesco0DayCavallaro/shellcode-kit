.global _start
.hidden _start

.section .text

_start:
    adr x0, encoded_data
    mov x1, #encoded_len
    mov x2, #0xAA

decode_loop:
    ldrb w3, [x0]
    eor w3, w3, w2
    strb w3, [x0]
    add x0, x0, #1
    subs x1, x1, #1
    b.ne decode_loop

    adr x0, encoded_data
    br x0

encoded_data:
    .fill encoded_len, 1, 0xCC

encoded_len = 32