# [![Hashr](.github/hashr.svg)](https://archivist.over-yonder.tech/?utm_source=github&utm_medium=organic-social&utm_campaign=hashr&utm_content=readme-banner)

| CPU time (ms) ↓ | Ryzen 7 5800X3D | Intel N100 (VM) |
| --- | ---: | ---: |
| **Hashr (Odin)** | **107.7** | **128.1** |
| RustCrypto + `md5-asm` | 168.1 | 211.6 |
| RustCrypto | 172.8 | 226.3 |
| Hashr, sequential | 147.2 | 179.7 |

Hashr used **36% less CPU time on the Ryzen** and **39% less on the N100** than RustCrypto with its x86-64 MD5 assembly implementation. We computed CRC32, MD5, SHA-1 and SHA-256 over the same 64 MiB in memory on one thread. The table shows the median of seven runs.

We wrote **Hashr** for [**Archivist**](https://archivist.over-yonder.tech/?utm_source=github&utm_medium=organic-social&utm_campaign=hashr&utm_content=readme-archivist), our game launcher. A disc image might be catalogued by MD5 in one place and SHA-1 in another. With Hashr we can check both as we unpack it.

We've extracted the library from Archivist so you can use it in your own Odin projects. It computes any combination of CRC32, MD5, SHA-1 and SHA-256 in one pass.

## Quick start

In an empty directory, run `git clone https://github.com/overyonder/hashr.git`.

Save this example as `main.odin` next to the `hashr` folder and run `odin run .` in the same directory.

```odin
package main

import "core:fmt"
import "hashr"

main :: proc() {
    data := []u8{'a', 'b', 'c'}
    sums := hashr.sum(data)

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

The symbol next to Hashr is ᚼ, the letter H in the Younger Futhark. The pattern in the banner represents the four checksums of `abc`. Each column is a byte with the most significant bit at the top. Orange squares are ones.

You can also tell `sum` which checksums you need. For the two catalogues above, we'd use `hashr.sum(data, {.MD5, .SHA1})`.

The `size` field counts the bytes and `known` tells you which fields the result contains. CRC32 is returned in big-endian order.

Use MD5 and SHA-1 to match existing catalogues. They're unsuitable for detecting deliberate tampering.

## Streaming

Call `feed` whenever you have more bytes. You can split the input anywhere, even in the middle of a block. Try this inside `main` after the call to `sum`.

```odin
stream: hashr.Digest
hashr.begin(&stream, hashr.ALL)
hashr.feed(&stream, data[:1])
hashr.feed(&stream, data[1:])

result: hashr.Result
hashr.finish(&stream, &result)
assert(result == sums)
```

Call `finish` once per stream. To use the same `Digest` again on another file, call `begin` and then pass a fresh `Result` to `finish`.

## How the comparison works

On x86-64 processors with SHA extensions we can interleave MD5's integer arithmetic with the instructions for SHA-1. SHA-256 can join them on the same thread. We compute CRC32 separately for each chunk. On other architectures we use Odin's standard library.

We measured the routines in Archivist before extracting them into Hashr. For the sequential row, we ran each routine by itself. The assembly comparison uses RustCrypto's `md-5 0.10.6` with `md5-asm 0.5.2`. The other RustCrypto row uses `md-5 0.11.0`.

[**Faster ROM Hashing**](https://archivist.over-yonder.tech/hashing?utm_source=github&utm_medium=organic-social&utm_campaign=hashr&utm_content=readme-benchmarks) describes the implementation and includes timings for other combinations of hashes, smaller inputs and the RustCrypto libraries.

## Testing

We used Odin `dev-2026-12`. Run `odin test . -o:speed` from the package directory to compare every combination of checksums with Odin's standard library, both on whole buffers and on streams split into uneven chunks.
