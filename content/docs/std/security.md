---
title: Security
---

## Overview

`SecureMemory` in `std::security` holds the operations on secrets (keys, MAC tags, tokens, password hashes) that the
optimizer must not change. Ordinary code gets them wrong in ways no test notices:

- zeroing a buffer right before it is freed or goes out of scope is a dead store, which the optimizer removes, so the
  secret stays in freed memory;
- comparing with `==` stops at the first different byte, so the time taken tells an attacker how much of a forged tag
  was right, and a hand-written loop can be turned into the same early exit.

```djinn
import std::security;
```

| Function | Description |
|---|---|
| `SecureMemory.wipe(i8* data, size length)` | `unsafe`; overwrites the bytes with zeros, kept even when the memory is freed right after |
| `SecureMemory.constant_time_equals(str expected, str received) → bool` | the time depends only on the length of `received`: not on the secret's bytes, its length, or where the two differ |

Both run in the C runtime: wiping uses `SecureZeroMemory` (Windows) or `explicit_bzero` (glibc, BSDs; volatile stores elsewhere), and
both sit behind a compiler barrier (an empty `asm` that clobbers memory), so no optimization of Djinn code or of the
runtime can undo them. They are not available on the JavaScript target.

Pass the secret (the right tag, the stored token) as `expected` and what arrived as `received`. Every byte of
`received` is read even when the lengths differ: past the end of `expected` the index is masked to its first byte
instead of branched on, and the length mismatch is folded into the result arithmetically. So the time tells the sender
only the length they sent. The functions are never inlined, so not even link-time optimization sees through them.

## Checking a tag

```djinn
byte_buffer expected = byte_buffer();
Hash.hmac_sha256(key, payload, &expected);
if (!SecureMemory.constant_time_equals(expected.as_str(), received_tag)) {
    return false;
}
```

`Hash.sha256` and `Hash.hmac_sha256` wipe their own state, padded key and intermediate hashes with
`SecureMemory.wipe` before releasing them.
