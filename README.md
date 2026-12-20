# [![Hæshr, a six-spoke rune and a longship by moonlight](.github/haeshr.svg)](https://archivist.over-yonder.tech/tools?utm_source=github&utm_medium=organic-social&utm_campaign=archivist-tools&utm_content=haeshr-banner#haeshr)

**Hæshr** computes any combination of CRC-32 (IEEE), MD5, SHA-1 and SHA-256 over a buffer or stream in a single pass. We wrote the [four-checksum loop](https://github.com/overyonder/kambr/blob/83bbb1f97c08406efec4345e4981a8efe65d7ab7/demo/haeshr/haeshr.kambr) in [Kambr](https://kambr-lang.org/). On supported x86-64 CPUs, one thread runs all four calculations together. Hæshr ships the compiled instructions, so you only need Odin to use it.

[**Archivist**](https://archivist.over-yonder.tech/?utm_source=github&utm_medium=organic-social&utm_campaign=archivist-tools&utm_content=haeshr-product) checks game files against catalogues that use different checksums for the same disc image. With Hæshr, Archivist can calculate all four checksums as it unpacks the file.

## Minimal example

In an empty directory, run `git clone https://github.com/overyonder/haeshr.git`.

Save this example as `main.odin` next to the `haeshr` folder and run `odin run .` in the same directory.

```odin
package main

import "core:fmt"
import "haeshr"

main :: proc() {
    data := []u8{'a', 'b', 'c'}
    sums := haeshr.sum(data)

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

Select the checksums with a bitset, as in `haeshr.sum(data, {.MD5, .SHA1})`.

The `size` field counts the bytes and `known` tells you which fields the result contains. Hæshr writes CRC32 in big-endian order.

We include MD5 and SHA-1 for backwards compatibility with older preservation catalogues that still index them. They're not safe against deliberate tampering because it is possible to create two different files that have the same MD5 or SHA-1.

## Hashing in chunks

Call `feed` whenever you have more bytes. You can split the input anywhere, even in the middle of a block. Try this inside `main` after the call to `sum`.

```odin
stream: haeshr.Digest
haeshr.begin(&stream, haeshr.ALL)
haeshr.feed(&stream, data[:1])
haeshr.feed(&stream, data[1:])

result: haeshr.Result
haeshr.finish(&stream, &result)
assert(result == sums)
```

Call `finish` only once per stream. To use the same `Digest` again on another file, call `begin` and then pass a fresh `Result` to `finish`.

## How Hæshr uses Kambr

Hæshr uses [Kambr's four-checksum loop](https://github.com/overyonder/kambr/blob/83bbb1f97c08406efec4345e4981a8efe65d7ab7/demo/haeshr/haeshr.kambr) when you request MD5, SHA-1 and SHA-256 together on x86-64 with SHA, SSSE3, PCLMULQDQ and BMI1. The same loop computes CRC32 while those instructions run. Odin handles partial blocks, padding and streaming, and selects the other implementations for smaller sets of checksums and other CPUs.

To regenerate `kambr_amd64.odin` on Linux, build the linked Kambr revision and run `./generate.sh /path/to/kambr` with GCC and GNU awk installed.

[Kambr’s x86 scheduler](https://kambr-lang.org/docs/comparisons/#four-checksums-in-one-pass) cut CPU time from 97.1 ms in source order to 76.0 ms with interleaving. Hæshr now uses that schedule. We measured the median of 21 runs on a single Ryzen 7 5800X3D thread over 64 MiB. [Compare the schedules](https://kambr-lang.org/docs/playground/#lesson-13).

The interleaved Kambr loop used **16% less CPU time** than Hæshr’s earlier Odin implementation in that test.

| CPU time for 64 MiB | Ryzen 7 5800X3D |
| --- | ---: |
| **Hæshr (Kambr, interleaved)** | **76.0 ms** |
| Hand-scheduled assembly | 78.9 ms |
| Hæshr (earlier Odin build) | 90.5 ms |
| Kambr, source order | 97.1 ms |

## Earlier Odin benchmarks

Before integrating Kambr, Hæshr’s Odin implementation used **36% less CPU time on the Ryzen** and **39% less on the N100** than RustCrypto with assembly MD5. We measured all four checksums over 64 MiB in memory on one thread and took the median of seven runs.

| CPU time (ms) ↓ | Ryzen 7 5800X3D | Intel N100 (VM) |
| --- | ---: | ---: |
| **Hæshr (earlier Odin build)** | **107.7** | **128.1** |
| RustCrypto + `md5-asm` | 168.1 | 211.6 |
| RustCrypto | 172.8 | 226.3 |
| Hæshr, sequential | 147.2 | 179.7 |

On x86-64 processors with SHA extensions the original Odin implementation interleaves MD5's integer arithmetic with the instructions for SHA-1 and SHA-256. It computes CRC32 separately for each chunk.

We measured the routines in Archivist before extracting them into Hæshr. For the sequential row, we ran each routine by itself. The assembly comparison uses RustCrypto's `md-5 0.10.6` with `md5-asm 0.5.2`. The other RustCrypto row uses `md-5 0.11.0`.

See our [full hashing benchmark write-up](https://archivist.over-yonder.tech/hashing?utm_source=github&utm_medium=organic-social&utm_campaign=archivist-tools&utm_content=haeshr-benchmarks) for the implementation details, smaller input sizes, other checksum combinations and the RustCrypto comparisons.

## Run the tests

Run `odin test . -o:speed` from the package directory to compare every combination of checksums with Odin's standard library, both on whole buffers and on streams split into uneven chunks (tested with Odin `dev-2026-12`).

[See how Archivist uses Hæshr, Kambr and Skjár](https://archivist.over-yonder.tech/tools?utm_source=github&utm_medium=organic-social&utm_campaign=archivist-tools&utm_content=haeshr-readme).
