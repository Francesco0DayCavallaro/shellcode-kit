# Shellcode Development Kit

Position-independent shellcode templates, encoders, and test harness for **x86-64** and **AArch64** Linux.

##### **DISCLAIMER: For authorized security research and educational purposes only**

## Quick Start

### Requirements
- **clang** (LLVM 15+)
- **ld.lld** (LLVM linker)
- **llvm-objcopy** (or GNU objcopy)
- **Linux x86_64 or aarch64** for execution tests (WSL works on Windows)

### Build (Linux / WSL)
```bash
make            # builds both x86_64 and aarch64
make x86_64     # builds x86_64 only
make aarch64    # builds aarch64 only
make test       # runs in-memory execution test (requires Linux)
make badbytes   # checks for common bad bytes
make clean      # removes build artifacts
```

### Build (Windows - Manual)
```powershell
# x86_64 shellcode
clang -ffreestanding -nostdlib -Wall -Wextra -O2 -pipe -fno-pic -fno-pie -target x86_64-unknown-linux-gnu -march=x86-64 -c -o build/x86_64/execve_shellcode.o arch/x86_64/execve_shellcode.S
ld.lld -static -nostdlib -z max-page-size=4096 --omagic -m elf_x86_64 -T arch/x86_64/shellcode.ld -o build/x86_64/execve_shellcode.elf build/x86_64/execve_shellcode.o
llvm-objcopy -O binary -j .text build/x86_64/execve_shellcode.elf build/x86_64/execve_shellcode.bin

# aarch64 shellcode
clang -ffreestanding -nostdlib -Wall -Wextra -O2 -pipe -fno-pic -fno-pie -target aarch64-unknown-linux-gnu -march=armv8-a -c -o build/aarch64/execve_shellcode.o arch/aarch64/execve_shellcode.S
ld.lld -static -nostdlib -z max-page-size=4096 --omagic -m aarch64linux -T arch/aarch64/shellcode.ld -o build/aarch64/execve_shellcode.elf build/aarch64/execve_shellcode.o
llvm-objcopy -O binary -j .text build/aarch64/execve_shellcode.elf build/aarch64/execve_shellcode.bin

# Encoder (both arches)
clang ... -c -o build/x86_64/encoder.o src/encoder.c
ld.lld ... -m elf_x86_64 -T arch/x86_64/shellcode.ld -o build/x86_64/encoder.elf build/x86_64/encoder.o
llvm-objcopy -O binary -j .text build/x86_64/encoder.elf build/x86_64/encoder.bin

# Decoder stubs
clang ... -c -o build/x86_64/decoder_stub.o arch/x86_64/decoder_stub.S
ld.lld ... -T arch/x86_64/shellcode.ld -o build/x86_64/decoder_stub.elf build/x86_64/decoder_stub.o
llvm-objcopy -O binary -j .text build/x86_64/decoder_stub.elf build/x86_64/decoder_stub.bin
```

## Output Structure

```
build/
├── x86_64/
│   ├── execve_shellcode.bin   # 27 bytes - raw /bin/sh execve
│   ├── execve_shellcode.elf
│   ├── encoder.bin            # 1355 bytes - encoder stub
│   ├── encoder.elf
│   ├── decoder_stub.bin       # 76 bytes - XOR decoder
│   ├── decoder_stub.elf
│   ├── test_runner            # 6008 bytes - test executable
│   └── *.o                    # object files
└── aarch64/
    ├── execve_shellcode.bin   # 52 bytes - raw /bin/sh execve
    ├── execve_shellcode.elf
    ├── encoder.bin            # 1232 bytes - encoder stub
    ├── encoder.elf
    ├── decoder_stub.bin       # 76 bytes - XOR decoder
    ├── decoder_stub.elf
    ├── test_runner            # 3488 bytes - test executable
    └── *.o                    # object files
```

## Components

### Shellcode Templates (`arch/*/execve_shellcode.S`)
Minimal `execve("/bin/sh", NULL, NULL)` via direct syscall.

| Arch | Size | Syscall | Technique |
|------|------|---------|-----------|
| **x86_64** | **27 bytes** | 59 (`execve`) | Stack string `/bin//sh`, RIP-relative |
| **AArch64** | **52 bytes** | 221 (`execve`) | Stack string via `mov`/`movk`, PC-relative |

Both are:
- **Position-independent** (no absolute addresses)
- **Null-free** in code section (x86_64 uses `//` trick)
- **Freestanding** (`-ffreestanding -nostdlib`)

### Encoder (`src/encoder.c`, `src/encoder_main.c`)

**5 Encoding Types:**

| Type | ID | Operation | Reversible |
|------|----|-----------|------------|
| `ENC_XOR` | 0 | `byte ^ key` | ✅ |
| `ENC_ADD` | 1 | `byte + key` | ✅ |
| `ENC_ROL` | 2 | `rotl8(byte, key & 7)` | ✅ |
| `ENC_ROR` | 3 | `rotr8(byte, key & 7)` | ✅ |
| `ENC_POLY` | 4 | `rotl8(byte ^ key, key & 7) + key` (4 layers) | ✅ |

**Features:**
- **Automatic key finder** — scans keys 1..254 avoiding configurable bad bytes
- **Round-trip verification** — `encode → decode = original`
- **Polymorphic multi-layer** — 4 different keys, each layer re-encoded
- **Bad byte avoidance** — configurable deny-list (default: `00 0a 0d 2f 3a 3b 3c 3e 3f 40 5c 7c`)

**API:**
```c
typedef struct {
    uint8_t *data;
    size_t len;
    uint8_t key;
    encoder_type_t type;
    uint8_t *bad_bytes;
    size_t bad_bytes_len;
} encoder_ctx_t;

int encoder_encode(encoder_ctx_t *ctx);           // encode in-place
int encoder_decode(encoder_ctx_t *ctx);           // decode in-place
int encoder_find_key(data, len, type, bad, bad_len, &key);  // auto-find safe key
int encoder_polymorphic(data, len, bad, bad_len, out, &out_len); // 4-layer POLY
```

### Decoder Stubs (`arch/*/decoder_stub.S`)
Self-contained XOR decoders, position-independent.

| Arch | Size | Instruction |
|------|------|-------------|
| x86_64 | 76 bytes | `xorb $key, (%rdi)` loop |
| AArch64 | 76 bytes | `eor w3, w3, w2` / `strb` loop |

**Usage:** Prepend `decoder_stub.bin` + encoded shellcode → single executable blob that decodes in-place and jumps to payload.

### Test Harness (`src/test_runner.c`)
Freestanding test executable (no libc):
- Validates **all 5 encoder types** round-trip
- Checks **bad byte avoidance** on encoded output
- Maps **RWX memory** via `mmap(PROT_READ|PROT_WRITE|PROT_EXEC, MAP_PRIVATE|MAP_ANONYMOUS)`
- Copies shellcode and **executes** — should spawn `/bin/sh`
- Uses inline syscalls: `write`, `exit`, `mmap` (via `arch/*/syscalls.S`)

## Bad Bytes

Default deny-list (common shellcode filters):

| Byte | Char | Reason |
|------|------|--------|
| `0x00` | NUL | String terminator |
| `0x0a` | `\n` | Line feed |
| `0x0d` | `\r` | Carriage return |
| `0x2f` | `/` | Path separator |
| `0x3a` | `:` | Colon |
| `0x3b` | `;` | Semicolon |
| `0x3c` | `<` | LT |
| `0x3e` | `>` | GT |
| `0x3f` | `?` | Question |
| `0x40` | `@` | At sign |
| `0x5c` | `\` | Backslash |
| `0x7c` | `\|` | Pipe |

Customize in `src/test_runner.c:112` and `src/encoder.c:17-18`.

## Architecture Details

### x86-64 (System V AMD64 ABI)
- **Syscall**: `rax` = number, `rdi/rsi/rdx/r10/r8/r9` = args
- **execve** = 59
- **String data**: pushed to stack, referenced via `rsp` (RIP-relative not needed)

### AArch64 (AAPCS64)
- **Syscall**: `x8` = number, `x0-x5` = args
- **execve** = 221
- **String data**: built in register via `mov`/`movk`, stored to stack via `str`

## Usage Example

```c
// 1. Raw shellcode
uint8_t shellcode[] = { 0x48,0x31,0xc0,... };
size_t len = sizeof(shellcode);

// 2. Configure encoder
encoder_ctx_t ctx = {
    .data = shellcode,
    .len = len,
    .type = ENC_XOR,
    .bad_bytes = default_bad_bytes,
    .bad_bytes_len = sizeof(default_bad_bytes)
};

// 3. Find safe key
uint8_t key;
encoder_find_key(shellcode, len, ENC_XOR, ctx.bad_bytes, ctx.bad_bytes_len, &key);
ctx.key = key;

// 4. Encode
encoder_encode(&ctx);
// ctx.data now holds encoded shellcode

// 5. Deploy: decoder_stub.bin + ctx.data → RWX memory → execute
```

## Testing

```bash
# On Linux/WSL:
make test
# Output:
# === x86_64 shellcode test ===
# Original shellcode length: 001b
# Bad byte check (original): PASS - clean
# Testing encoders...
#   Type 0 key=0xXX: PASS
#     Round-trip: PASS
#   Type 1 key=0xXX: PASS
#   ...
# Testing in-memory execution...
# Shellcode copied to RWX memory
# Executing... (should spawn /bin/sh)
```

## Project Structure

```
shellcode-kit/
├── Makefile                    # Build orchestration
├── LICENSE                     # MIT
├── README.md                   # This file
├── .gitignore
├── arch/
│   ├── x86_64/
│   │   ├── execve_shellcode.S  # 27B shellcode
│   │   ├── decoder_stub.S      # XOR decoder
│   │   ├── syscalls.S          # write/exit/mmap
│   │   └── shellcode.ld        # Linker script (base 0x1000, --omagic)
│   └── aarch64/
│       ├── execve_shellcode.S  # 52B shellcode
│       ├── decoder_stub.S      # XOR decoder
│       ├── syscalls.S          # write/exit/mmap
│       └── shellcode.ld
├── src/
│   ├── encoder.c               # Encoder library (5 types, key finder, polymorphic)
│   ├── encoder_main.c          # Minimal _start for encoder.bin
│   └── test_runner.c           # Test harness (freestanding)
├── build/                      # Generated artifacts (gitignored)
│   ├── x86_64/
│   └── aarch64/
└── test/                       # (reserved for future unit tests)
```

## Related Projects

- [`freestanding-elf-stub`](https://github.com/Francesco0DayCavallaro/freestanding-elf-stub) — Minimal ELF templates (x86_64/aarch64)
- [`ghidra-headless-triage`](https://github.com/Francesco0DayCavallaro/ghidra-headless-triage) — Static binary analysis via Ghidra

## License

MIT — see [LICENSE](LICENSE).
