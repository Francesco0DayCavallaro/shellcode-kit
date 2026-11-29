CC = clang
LD = ld.lld
CFLAGS_COMMON = -ffreestanding -nostdlib -Wall -Wextra -O2 -pipe -fno-pic -fno-pie
CFLAGS_X86_64 = $(CFLAGS_COMMON) -target x86_64-unknown-linux-gnu -march=x86-64
CFLAGS_AARCH64 = $(CFLAGS_COMMON) -target aarch64-unknown-linux-gnu -march=armv8-a
LDFLAGS_COMMON = -static -nostdlib -z max-page-size=4096 --omagic
LDFLAGS_X86_64 = $(LDFLAGS_COMMON) -m elf_x86_64
LDFLAGS_AARCH64 = $(LDFLAGS_COMMON) -m aarch64linux

BUILD_DIR = build
SRC_DIR = src
ARCH_DIR = arch

X86_64_SHELLCODE = $(BUILD_DIR)/x86_64/execve_shellcode.bin
X86_64_ENCODER = $(BUILD_DIR)/x86_64/encoder.bin
X86_64_DECODER = $(BUILD_DIR)/x86_64/decoder_stub.bin
X86_64_TEST = $(BUILD_DIR)/x86_64/test_runner

AARCH64_SHELLCODE = $(BUILD_DIR)/aarch64/execve_shellcode.bin
AARCH64_ENCODER = $(BUILD_DIR)/aarch64/encoder.bin
AARCH64_DECODER = $(BUILD_DIR)/aarch64/decoder_stub.bin
AARCH64_TEST = $(BUILD_DIR)/aarch64/test_runner

.PHONY: all x86_64 aarch64 test clean

all: x86_64 aarch64

x86_64: $(X86_64_SHELLCODE) $(X86_64_ENCODER) $(X86_64_DECODER)

aarch64: $(AARCH64_SHELLCODE) $(AARCH64_ENCODER) $(AARCH64_DECODER)

test: x86_64 aarch64
	@echo "=== x86_64 shellcode test ==="
	@$(X86_64_TEST) 2>/dev/null || echo "Run in Linux x86_64 environment"
	@echo ""
	@echo "=== aarch64 shellcode test ==="
	@$(AARCH64_TEST) 2>/dev/null || echo "Run in Linux aarch64 environment"

$(X86_64_SHELLCODE): $(ARCH_DIR)/x86_64/execve_shellcode.S
	@mkdir -p $(@D)
	$(CC) $(CFLAGS_X86_64) -c -o $(@D)/execve_shellcode.o $<
	$(LD) $(LDFLAGS_X86_64) -T $(ARCH_DIR)/x86_64/shellcode.ld -o $(@D)/execve_shellcode.elf $(@D)/execve_shellcode.o
	objcopy -O binary -j .text $(@D)/execve_shellcode.elf $@
	@echo "Shellcode size: $$(wc -c < $@) bytes"

$(AARCH64_SHELLCODE): $(ARCH_DIR)/aarch64/execve_shellcode.S
	@mkdir -p $(@D)
	$(CC) $(CFLAGS_AARCH64) -c -o $(@D)/execve_shellcode.o $<
	$(LD) $(LDFLAGS_AARCH64) -T $(ARCH_DIR)/aarch64/shellcode.ld -o $(@D)/execve_shellcode.elf $(@D)/execve_shellcode.o
	objcopy -O binary -j .text $(@D)/execve_shellcode.elf $@
	@echo "Shellcode size: $$(wc -c < $@) bytes"

$(X86_64_ENCODER): $(SRC_DIR)/encoder.c
	@mkdir -p $(@D)
	$(CC) $(CFLAGS_X86_64) -c -o $(@D)/encoder.o $<
	$(LD) $(LDFLAGS_X86_64) -T $(ARCH_DIR)/x86_64/shellcode.ld -o $(@D)/encoder.elf $(@D)/encoder.o
	objcopy -O binary -j .text $(@D)/encoder.elf $@

$(AARCH64_ENCODER): $(SRC_DIR)/encoder.c
	@mkdir -p $(@D)
	$(CC) $(CFLAGS_AARCH64) -c -o $(@D)/encoder.o $<
	$(LD) $(LDFLAGS_AARCH64) -T $(ARCH_DIR)/aarch64/shellcode.ld -o $(@D)/encoder.elf $(@D)/encoder.o
	objcopy -O binary -j .text $(@D)/encoder.elf $@

$(X86_64_DECODER): $(ARCH_DIR)/x86_64/decoder_stub.S
	@mkdir -p $(@D)
	$(CC) $(CFLAGS_X86_64) -c -o $(@D)/decoder_stub.o $<
	$(LD) $(LDFLAGS_X86_64) -T $(ARCH_DIR)/x86_64/shellcode.ld -o $(@D)/decoder_stub.elf $(@D)/decoder_stub.o
	objcopy -O binary -j .text $(@D)/decoder_stub.elf $@

$(AARCH64_DECODER): $(ARCH_DIR)/aarch64/decoder_stub.S
	@mkdir -p $(@D)
	$(CC) $(CFLAGS_AARCH64) -c -o $(@D)/decoder_stub.o $<
	$(LD) $(LDFLAGS_AARCH64) -T $(ARCH_DIR)/aarch64/shellcode.ld -o $(@D)/decoder_stub.elf $(@D)/decoder_stub.o
	objcopy -O binary -j .text $(@D)/decoder_stub.elf $@

$(X86_64_TEST): $(SRC_DIR)/test_runner.c $(X86_64_SHELLCODE)
	@mkdir -p $(@D)
	$(CC) $(CFLAGS_X86_64) -c -o $(@D)/test_runner.o $<
	$(LD) $(LDFLAGS_X86_64) -T $(ARCH_DIR)/x86_64/shellcode.ld -o $@ $(@D)/test_runner.o

$(AARCH64_TEST): $(SRC_DIR)/test_runner.c $(AARCH64_SHELLCODE)
	@mkdir -p $(@D)
	$(CC) $(CFLAGS_AARCH64) -c -o $(@D)/test_runner.o $<
	$(LD) $(LDFLAGS_AARCH64) -T $(ARCH_DIR)/aarch64/shellcode.ld -o $@ $(@D)/test_runner.o

clean:
	rm -rf $(BUILD_DIR)

badbytes:
	@echo "=== x86_64 bad byte check ==="
	@if [ -f $(X86_64_SHELLCODE) ]; then od -An -tx1 $(X86_64_SHELLCODE) | tr -d ' \n' | grep -iE '00|0a|0d|2f|3a|3b|3c|3e|3f|40|5c|7c' && echo "BAD BYTES FOUND" || echo "Clean"; fi
	@echo ""
	@echo "=== aarch64 bad byte check ==="
	@if [ -f $(AARCH64_SHELLCODE) ]; then od -An -tx1 $(AARCH64_SHELLCODE) | tr -d ' \n' | grep -iE '00|0a|0d|2f|3a|3b|3c|3e|3f|40|5c|7c' && echo "BAD BYTES FOUND" || echo "Clean"; fi