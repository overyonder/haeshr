#+build !amd64
package haeshr

import "core:hash"

// Odin's own uses the CRC instructions of Arm processors.
@(private)
crc :: #force_inline proc "contextless" (data: []u8, seed: u32) -> u32 {
	return hash.crc32(data, seed)
}
