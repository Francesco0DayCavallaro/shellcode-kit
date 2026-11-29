.global sys_write
.hidden sys_write
.type sys_write, %function
sys_write:
    mov x8, #64
    svc #0
    ret

.global sys_exit
.hidden sys_exit
.type sys_exit, %function
sys_exit:
    mov x8, #93
    svc #0
    ret

.global sys_mmap
.hidden sys_mmap
.type sys_mmap, %function
sys_mmap:
    mov x8, #222
    svc #0
    ret