.global _start
.hidden _start

.section .text

_start:
    eor x0, x0, x0
    eor x1, x1, x1
    eor x2, x2, x2
    mov x8, #221

    mov x3, #0x6e
    movk x3, #0x6962, lsl #16
    movk x3, #0x6873, lsl #32
    movk x3, #0x2f, lsl #48
    str x3, [sp, #-8]!
    mov x0, sp
    eor x1, x1, x1
    eor x2, x2, x2

    svc #0