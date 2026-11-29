#include "encoder.c"

void _start(void) {
    encoder_ctx_t ctx = {0};
    encoder_encode(&ctx);
    encoder_decode(&ctx);
    encoder_find_key(NULL, 0, ENC_XOR, NULL, 0, NULL);
    encoder_polymorphic(NULL, 0, NULL, 0, NULL, NULL);
}