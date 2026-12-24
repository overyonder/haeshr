#+build !amd64
package haeshr

import "core:crypto/legacy/sha1"
import "core:crypto/sha2"
import "core:hash"

// Odin's own uses the CRC instructions of Arm processors.
@(private)
crc :: #force_inline proc "contextless" (data: []u8, seed: u32) -> u32 {
	return hash.crc32(data, seed)
}

@(private)
sha1_bytes :: #force_inline proc(ctx: ^sha1.Context, data: []u8) {
	sha1.update(ctx, data)
}

@(private)
sha256_bytes :: #force_inline proc(ctx: ^sha2.Context_256, data: []u8) {
	sha2.update(ctx, data)
}
