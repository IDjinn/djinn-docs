---
title: Hashing
---

## Overview

`Hash` in `std::hashing` has fast hashes for tables and SHA-256 with HMAC for integrity. The encoders in
`std::encoding` (`Hex`, `Base64`) turn digests into text.

```djinn
import std::hashing;
import std::encoding;

string digest = Hash.sha256_hex("abc");
string tag = Hash.hmac_sha256_hex("secret key", "message");
```

## Functions

| Function | Description |
|---|---|
| `fnv1a_32(str) → u32`, `fnv1a_64(str) → u64` | FNV-1a, for hash tables (`fnv1a_32` is `constexpr`) |
| `xxh64(str, u64 seed) → u64` | xxHash64, for hash tables and checksums |
| `sha256(str, byte_buffer* digest)` | appends the 32-byte SHA-256 digest |
| `sha256_hex(str) → string` | the digest as lowercase hex |
| `hmac_sha256(str key, str data, byte_buffer* digest)` | appends the 32-byte HMAC-SHA256 tag (RFC 2104) |
| `hmac_sha256_hex(str key, str data) → string` | the tag as lowercase hex |
| `same_bytes(str, str) → bool` | compares in a time that depends only on the lengths |

FNV-1a and xxHash64 are not cryptographic: an attacker can make inputs that collide.

## Checking a tag

Compare tags, tokens and other secrets with `same_bytes`, not `==`. `==` stops at the first different byte, so the time
it takes tells an attacker how much of a forged tag was right.

```djinn
byte_buffer expected = byte_buffer();
Hash.hmac_sha256(key, payload, &expected);
if (!Hash.same_bytes(expected.as_str(), received_tag)) {
    return false;
}
```

## Encodings

| Function | Description |
|---|---|
| `Hex.encode(str, bool upper) → string` | |
| `Hex.decode(str, byte_buffer*) → bool` | false for text that is not hex |
| `Base64.encode(str, bool url_safe) → string` | RFC 4648; `url_safe` uses `-` and `_` |
| `Base64.decode(str, byte_buffer*) → bool` | false for text that is not Base64 |
