# Odin multidigest

Calculate CRC32, MD5, SHA-1 and SHA-256 while reading a file once. Pick the fields you need. On x86-64 CPUs with SHA extensions, MD5 integer work overlaps the hardware SHA instructions on one thread. CRC32 runs separately on the same input chunks. Other CPUs use the portable implementations from Odin.

Clone this repository beside your program and import the package by its relative path.

```odin
package main

import digest "../odin-multidigest"
import "core:fmt"

main :: proc() {
    data := []u8{1, 2, 3, 4}
    result := digest.sum(data, {.MD5, .SHA1})
    fmt.println(result.md5, result.sha1)

    stream: digest.Digest
    digest.begin(&stream, digest.ALL)
    digest.feed(&stream, data[:1])
    digest.feed(&stream, data[1:])
    complete: digest.Result
    digest.finish(&stream, &complete)
    fmt.println(complete.size, complete.sha256)
}
```

The result records the byte count and which fields are present. CRC32 bytes are big-endian. Finish a stream once, then call `begin` before reusing it. Use these checksums for file identification and compatibility. MD5 and SHA-1 are unsuitable for security checks.

Run `odin test . -o:speed` to compare whole buffers and fragmented streams against Odin's standard library. Tested with Odin dev-2026-12.
