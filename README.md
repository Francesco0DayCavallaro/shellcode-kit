# shellcode-kit
Position-independent shellcode development kit for x86-64 and AArch64 Linux. Includes minimal execve("/bin/sh") shellcode (27B/52B), 5-type encoder (XOR/ADD/ROL/ROR/POLY) with automatic bad-byte key finder and polymorphic multi-layer encoding, XOR decoder stubs, and a freestanding test harness with in-memory RWX execution via mmap.
