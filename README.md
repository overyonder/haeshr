# [![multidigest · File hashing for Odin, built for Archivist](.github/multidigest.svg)](https://archivist.over-yonder.tech/?utm_source=github&utm_medium=organic-social&utm_campaign=odin-multidigest&utm_content=readme-banner)

We wrote **multidigest** for [**Archivist**](https://archivist.over-yonder.tech/?utm_source=github&utm_medium=organic-social&utm_campaign=odin-multidigest&utm_content=readme-archivist), our game launcher. A disc image might be catalogued by MD5 in one place and SHA-1 in another. With multidigest we can check both as we unpack it.

We've extracted the library from Archivist so you can use it in your own Odin projects. It computes any combination of CRC32, MD5, SHA-1 and SHA-256 in one pass.

## Quick start

In an empty directory, run `git clone https://github.com/overyonder/odin-multidigest.git`.

Save this example as `main.odin` next to the `odin-multidigest` folder and run `odin run .` in the same directory.

```odin
package main

import "core:fmt"
import multi "odin-multidigest"

main :: proc() {
    data := []u8{'a', 'b', 'c'}
    sums := multi.sum(data)

    show(sums.crc32[:])
    show(sums.md5[:])
    show(sums.sha1[:])
    show(sums.sha256[:])
}

show :: proc(bytes: []u8) {
    for b in bytes {
        fmt.printf("%02x", b)
    }
    fmt.println()
}
```

The pattern in the banner represents the four checksums of `abc`. Each column is a byte with the most significant bit at the top. Orange squares are ones.

You can also tell `sum` which checksums you need. For the two catalogues above, we'd use `multi.sum(data, {.MD5, .SHA1})`.

The `size` field counts the bytes and `known` tells you which fields the result contains. CRC32 is returned in big-endian order.

Use MD5 and SHA-1 to match existing catalogues. They're unsuitable for detecting deliberate tampering.

## Streaming

Call `feed` whenever you have more bytes. You can split the input anywhere, even in the middle of a block. Try this inside `main` after the call to `sum`.

```odin
stream: multi.Digest
multi.begin(&stream, multi.ALL)
multi.feed(&stream, data[:1])
multi.feed(&stream, data[1:])

result: multi.Result
multi.finish(&stream, &result)
assert(result == sums)
```

Call `finish` once per stream. To use the same `Digest` again on another file, call `begin` and then pass a fresh `Result` to `finish`.

## Single-core timings

On x86-64 processors with SHA extensions we can interleave MD5's integer arithmetic with the instructions for SHA-1. SHA-256 can join them on the same thread. We compute CRC32 separately for each chunk. On other architectures we use Odin's standard library.

We timed Archivist calculating all four checksums for a 64 MiB buffer already in memory. For comparison we ran the same routines one at a time. Each figure is the median CPU time over seven runs on one thread.

| Time (ms) | Ryzen 7 5800X3D | Intel N100 (VM) |
| --- | ---: | ---: |
| **Interleaved** | **107.7** | **128.1** |
| Sequential | 147.2 | 179.7 |
| RustCrypto + `md5-asm` | 168.1 | 211.6 |
| RustCrypto | 172.8 | 226.3 |

[**Faster ROM Hashing**](https://archivist.over-yonder.tech/hashing?utm_source=github&utm_medium=organic-social&utm_campaign=odin-multidigest&utm_content=readme-benchmarks) describes the implementation and includes timings for other combinations of hashes, smaller inputs and the RustCrypto libraries.

## Testing

We used Odin `dev-2026-12`. Run `odin test . -o:speed` from the package directory to compare every combination of checksums with Odin's standard library, both on whole buffers and on streams split into uneven chunks.
