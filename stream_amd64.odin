package haeshr

import "core:sys/info"

@(private)
use_kambr: bool

@(init)
@(private)
prepare_kambr :: proc "contextless" () {
	use_kambr = info.cpu_features() >= info.CPU_Features{
		.sha, .ssse3, .pclmulqdq, .bmi1,
	}
}

// Translate at the edges of each feed. Keeping the public digest
// in its usual layout lets a scanner hand off any chain mid-file.
@(private)
kambr_blocks :: proc(d: ^Digest, data: []u8) {
	m, s, h := &d.md5.state, &d.sha.state, &d.sha256.h
	chain := [24]u32{
		m[0], m[1], m[2], m[3],
		s[3], s[2], s[1], s[0], 0, 0, 0, s[4],
		h[5], h[4], h[1], h[0], h[7], h[6], h[3], h[2],
		~d.crc, 0, 0, 0,
	}

	#assert(BLOCK_BYTES % 64 == 0)
	assert(len(data) % 64 == 0)
	for pos := 0; pos < len(data); pos += BLOCK_BYTES {
		n := min(BLOCK_BYTES, len(data) - pos)
		kambr_compress(&data[pos], i32(n/4), &chain, &KAMBR_ROUNDS, &KAMBR_SWAP)
		kambr_reduce_crc(&chain, &KAMBR_REDUCTION)
		chain[20], chain[21], chain[22], chain[23] = chain[22], 0, 0, 0
	}

	m^ = {chain[0], chain[1], chain[2], chain[3]}
	s^ = {chain[7], chain[6], chain[5], chain[4], chain[11]}
	h^ = {
		chain[15], chain[14], chain[19], chain[18],
		chain[13], chain[12], chain[17], chain[16],
	}
	if .CRC32 in d.active do d.crc = ~chain[20]
	bytes := u64(len(data))
	d.size += bytes
	d.md5.bitlen += bytes * 8
	d.sha.bitlen += bytes * 8
	d.sha256.length += bytes
}
