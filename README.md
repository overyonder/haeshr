# [![multidigest, a six-spoke rune and a longship by moonlight](.github/multidigest.svg)](https://archivist.over-yonder.tech/tools?utm_source=github&utm_medium=organic-social&utm_campaign=archivist-tools&utm_content=multidigest-banner#multidigest)

**multidigest** works out the CRC-32 (IEEE), MD5, SHA-1 and SHA-256 of a buffer or a stream in one pass. You can have any of them or all four, and on x86-64 processors with SHA instructions one thread does them all together. We wrote the [four-checksum loop](https://github.com/overyonder/kambr/blob/main/demo/multidigest/multidigest.kambr) in [Kambr](https://kambr-lang.org/), and the compiled instructions are included, so all you need is Odin.

[**Archivist**](https://archivist.over-yonder.tech/?utm_source=github&utm_medium=organic-social&utm_campaign=archivist-tools&utm_content=multidigest-product) checks your games against catalogues, and they don't all use the same checksum. With multidigest it can get all four while it unpacks the file.

## Minimal example

In an empty directory, run `git clone https://github.com/overyonder/multidigest.git`.

Save this example as `main.odin` next to the `multidigest` folder and run `odin run .` in the same directory.

```odin
package main

import "core:fmt"
import "multidigest"

main :: proc() {
    data := []u8{'a', 'b', 'c'}
    sums := multidigest.sum(data)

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

Select the checksums with a bitset, as in `multidigest.sum(data, {.MD5, .SHA1})`.

The `size` field counts the bytes and `known` tells you which fields the result contains. multidigest writes CRC32 in big-endian order.

MD5 and SHA-1 are here because a lot of preservation catalogues still use them. Don't rely on them for security. People have made pairs of different files with the same MD5 and the same SHA-1.

## Hashing in chunks

Call `feed` whenever you have more bytes. You can split the input anywhere, even in the middle of a block. Try this inside `main` after the call to `sum`.

```odin
stream: multidigest.Digest
multidigest.begin(&stream, multidigest.ALL)
multidigest.feed(&stream, data[:1])
multidigest.feed(&stream, data[1:])

result: multidigest.Result
multidigest.finish(&stream, &result)
assert(result == sums)
```

Call `finish` only once per stream. To use the same `Digest` again on another file, call `begin` and then pass a fresh `Result` to `finish`.

## How fast it is

MD5 is the slow one. Each step has to wait for the one before, and most of the processor has nothing to do in the meantime. So we put the instructions for SHA-1, SHA-256 and CRC-32 in the gaps, and one thread does all four at once. Our first version did this in Odin. Now Kambr decides which instruction goes where, and that took off another **16%**, from 90.5 ms down to 76.0 ms.

| CPU time for 64 MiB | Ryzen 7 5800X3D |
| --- | ---: |
| **multidigest** | **76.0 ms** |
| The Odin loop, reordered by hand in assembly | 78.9 ms |
| multidigest's first version, in Odin | 90.5 ms |
| The same loop with nothing interleaved | 97.1 ms |
| RustCrypto with assembly MD5 | 161.3 ms |
| RustCrypto | 166.2 ms |

These are medians of 21 runs on one thread, reading 32 KiB at a time. [Kambr's site](https://kambr-lang.org/docs/comparisons/#four-checksums-in-one-pass) has the details, and you can [compare the schedules](https://kambr-lang.org/docs/playground/#lesson-13) in your browser. There's a [longer article](https://archivist.over-yonder.tech/hashing?utm_source=github&utm_medium=organic-social&utm_campaign=archivist-tools&utm_content=multidigest-benchmarks) with smaller files and other combinations of checksums.

It was already quick before Kambr. In an earlier test our Odin version used **36% less CPU time on the Ryzen** and **39% less on an Intel N100** than RustCrypto with assembly MD5.

| CPU time for 64 MiB, before Kambr | Ryzen 7 5800X3D | Intel N100 (VM) |
| --- | ---: | ---: |
| **multidigest, in Odin** | **107.7 ms** | **128.1 ms** |
| multidigest, one checksum after another | 147.2 ms | 179.7 ms |
| RustCrypto with assembly MD5 | 168.1 ms | 211.6 ms |
| RustCrypto | 172.8 ms | 226.3 ms |

Those are medians of seven runs on one thread, with all 64 MiB in memory. The Odin version interleaved MD5 with SHA-1 and SHA-256, and did CRC32 separately for each chunk. We timed them inside Archivist, when multidigest was still part of it. RustCrypto was `md-5 0.11.0`, or `md-5 0.10.6` and `md5-asm 0.5.2` for the row with assembly.

You get the fast loop when you ask for MD5, SHA-1 and SHA-256 together on an x86-64 processor with SHA, SSSE3, PCLMULQDQ and BMI1. For anything else multidigest picks one of its Odin versions. Odin also handles partial blocks, padding and streaming.

The loop is in `kambr_amd64.odin`. To generate it again on Linux, build Kambr from the link at the top and run `./generate.sh /path/to/kambr`. You'll need GCC and GNU awk.

## Run the tests

`odin test . -o:speed` compares every combination of checksums with Odin's standard library, on whole buffers and on streams cut into uneven chunks. We use Odin `dev-2026-12`.

[See how Archivist uses multidigest, Kambr and Skjár](https://archivist.over-yonder.tech/tools?utm_source=github&utm_medium=organic-social&utm_campaign=archivist-tools&utm_content=multidigest-readme).
