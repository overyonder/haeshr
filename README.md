# [![Hashr, a six-spoke rune and a longship by moonlight](.github/hashr.svg)](https://archivist.over-yonder.tech/tools?utm_source=github&utm_medium=organic-social&utm_campaign=archivist-tools&utm_content=hashr-banner#hashr)

| CPU time (ms) ↓ | Ryzen 7 5800X3D | Intel N100 (VM) |
| --- | ---: | ---: |
| **Hashr (Odin)** | **107.7** | **128.1** |
| RustCrypto + `md5-asm` | 168.1 | 211.6 |
| RustCrypto | 172.8 | 226.3 |
| Hashr, sequential | 147.2 | 179.7 |

Hashr used **36% less CPU time on the Ryzen** and **39% less on the N100** than RustCrypto with its x86-64 MD5 assembly implementation. We computed CRC32, MD5, SHA-1 and SHA-256 over the same 64 MiB in memory on one thread. The table shows the median of seven runs.

This project was built for our game launcher [**Archivist**](https://archivist.over-yonder.tech/?utm_source=github&utm_medium=organic-social&utm_campaign=archivist-tools&utm_content=hashr-product). Some catalogues may use the MD5 of the disc image and others the SHA-1, but with this Odin library we can compute both as we unpack the file.

We've extracted the library from Archivist so you can use it in your own Odin projects. It computes any combination of CRC32, MD5, SHA-1 and SHA-256 in one pass.

## Minimal example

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

For `abc`, the four lines are CRC32, MD5, SHA-1 and SHA-256 in that order.

```text
352441c2
900150983cd24fb0d6963f7d28e17f72
a9993e364706816aba3e25717850c26c9cd0d89d
ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad
```

You can also tell `sum` which checksums you need. For the two catalogues above, we'd use `hashr.sum(data, {.MD5, .SHA1})`.

The `size` field counts the bytes and `known` tells you which fields the result contains. CRC32 is returned in big-endian order.

We include MD5 and SHA-1 for backwards compatibility with older preservation catalogues that still index them. They're not safe against deliberate tampering because it is possible to create two different files that have the same MD5 or SHA-1.

## Hashing in chunks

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

## Benchmark method

On x86-64 processors with SHA extensions we can interleave MD5's integer arithmetic with the instructions for SHA-1. SHA-256 can join them on the same thread. We compute CRC32 separately for each chunk. On other architectures we use Odin's standard library.

We measured the routines in Archivist before extracting them into Hashr. For the sequential row, we ran each routine by itself. The assembly comparison uses RustCrypto's `md-5 0.10.6` with `md5-asm 0.5.2`. The other RustCrypto row uses `md-5 0.11.0`.

See our [full hashing benchmark write-up](https://archivist.over-yonder.tech/hashing?utm_source=github&utm_medium=organic-social&utm_campaign=archivist-tools&utm_content=hashr-benchmarks) for the implementation details, smaller input sizes, other checksum combinations and the RustCrypto comparisons.

## How does order affect CPU time?

We used these four checksums to test the x86 scheduler in [Kambr](https://kambr.over-yonder.tech/docs/comparisons/#four-checksums-in-one-pass), our language for SIMD kernels. In that separate experiment the Kambr implementation took 97.1 ms in source order and 76.0 ms with the same instructions interleaved. [Compare the schedules](https://kambr.over-yonder.tech/docs/playground/#lesson-13) in the browser.

Hashr, Kambr and [Skjár](https://skjar.dev/) are [the open-source tools we built for Archivist](https://archivist.over-yonder.tech/tools?utm_source=github&utm_medium=organic-social&utm_campaign=archivist-tools&utm_content=hashr-readme).

The sail on Hashr’s longship carries ᚼ, the letter H in the Younger Futhark.

## Run the tests

We used Odin `dev-2026-12`. Run `odin test . -o:speed` from the package directory to compare every combination of checksums with Odin's standard library, both on whole buffers and on streams split into uneven chunks.
