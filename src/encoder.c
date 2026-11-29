#include <stdint.h>
#include <stddef.h>

typedef enum {
    ENC_XOR = 0,
    ENC_ADD = 1,
    ENC_ROL = 2,
    ENC_ROR = 3,
    ENC_POLY = 4
} encoder_type_t;

typedef struct {
    uint8_t *data;
    size_t len;
    uint8_t key;
    encoder_type_t type;
    uint8_t *bad_bytes;
    size_t bad_bytes_len;
} encoder_ctx_t;

static uint8_t rotl8(uint8_t x, int n) {
    return (x << n) | (x >> (8 - n));
}

static uint8_t rotr8(uint8_t x, int n) {
    return (x >> n) | (x << (8 - n));
}

static int contains_bad_byte(uint8_t byte, const uint8_t *bad_bytes, size_t bad_bytes_len) {
    for (size_t i = 0; i < bad_bytes_len; i++) {
        if (byte == bad_bytes[i]) return 1;
    }
    return 0;
}

static uint8_t encode_byte(uint8_t byte, uint8_t key, encoder_type_t type) {
    switch (type) {
        case ENC_XOR:
            return byte ^ key;
        case ENC_ADD:
            return byte + key;
        case ENC_ROL:
            return rotl8(byte, key & 7);
        case ENC_ROR:
            return rotr8(byte, key & 7);
        case ENC_POLY:
            return rotl8(byte ^ key, key & 7) + key;
        default:
            return byte;
    }
}

static uint8_t decode_byte(uint8_t byte, uint8_t key, encoder_type_t type) {
    switch (type) {
        case ENC_XOR:
            return byte ^ key;
        case ENC_ADD:
            return byte - key;
        case ENC_ROL:
            return rotr8(byte, key & 7);
        case ENC_ROR:
            return rotl8(byte, key & 7);
        case ENC_POLY:
            return rotl8(byte - key, key & 7) ^ key;
        default:
            return byte;
    }
}

int encoder_encode(encoder_ctx_t *ctx) {
    if (!ctx || !ctx->data || ctx->len == 0) return -1;

    for (size_t i = 0; i < ctx->len; i++) {
        uint8_t encoded = encode_byte(ctx->data[i], ctx->key, ctx->type);
        if (ctx->bad_bytes && contains_bad_byte(encoded, ctx->bad_bytes, ctx->bad_bytes_len)) {
            return -2;
        }
        ctx->data[i] = encoded;
    }
    return 0;
}

int encoder_decode(encoder_ctx_t *ctx) {
    if (!ctx || !ctx->data || ctx->len == 0) return -1;

    for (size_t i = 0; i < ctx->len; i++) {
        ctx->data[i] = decode_byte(ctx->data[i], ctx->key, ctx->type);
    }
    return 0;
}

int encoder_find_key(const uint8_t *data, size_t len, encoder_type_t type,
                     const uint8_t *bad_bytes, size_t bad_bytes_len, uint8_t *out_key) {
    for (uint8_t key = 1; key < 255; key++) {
        int ok = 1;
        for (size_t i = 0; i < len; i++) {
            uint8_t encoded = encode_byte(data[i], key, type);
            if (bad_bytes && contains_bad_byte(encoded, bad_bytes, bad_bytes_len)) {
                ok = 0;
                break;
            }
        }
        if (ok) {
            *out_key = key;
            return 0;
        }
    }
    return -1;
}

int encoder_polymorphic(const uint8_t *data, size_t len,
                        const uint8_t *bad_bytes, size_t bad_bytes_len,
                        uint8_t *out_data, size_t *out_len) {
    uint8_t keys[4];
    for (int layer = 0; layer < 4; layer++) {
        uint8_t key;
        if (encoder_find_key(data, len, ENC_POLY, bad_bytes, bad_bytes_len, &key) != 0) {
            return -1;
        }
        keys[layer] = key;
        for (size_t i = 0; i < len; i++) {
            out_data[i] = encode_byte(data[i], key, ENC_POLY);
        }
    }
    *out_len = len;
    return 0;
}