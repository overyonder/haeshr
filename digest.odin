package haeshr

import "base:runtime"
import "core:crypto/legacy/md5"
import "core:crypto/legacy/sha1"
import "core:crypto/sha2"
import "core:encoding/endian"

Hashset :: struct {
	crc32:  [4]u8,  // CRC-32 checksum
	md5:    [16]u8, // 128-bit file digest
	sha1:   [20]u8, // 160-bit file digest
	sha256: [32]u8, // 256-bit file digest
}

Field :: enum u8 {
	Size,
	CRC32,
	MD5,
	SHA1,
	SHA256,
}
Fields :: bit_set[Field; u8]
ALL :: Fields{.CRC32, .MD5, .SHA1, .SHA256}

Result :: struct {
	using hashes: Hashset,
	size:         u64,
	known:        Fields,
}

// Keep the active digests on the same hot cache lines of input.
// No read buffer is needed for a mapped file.
BLOCK_BYTES :: 32 * 1024

checksum :: #force_inline proc "contextless" (data: []u8, seed: u32 = 0) -> u32 {
	return crc(data, seed)
}

// All three digests append a set bit, zeroes and the original bit
// count. Only the byte order of the count differs.
#assert(sha1.BLOCK_SIZE == 64 && md5.BLOCK_SIZE == 64 && sha2.BLOCK_SIZE_256 == 64)
@(private)
pad_blocks :: #force_inline proc(tail: ^[128]u8, rest: []u8, bits: u64, $little: bool) -> int {
	n := copy(tail[:], rest)
	tail[n] = 0x80
	size := n < 56 ? 64 : 128
	count := bits + u64(n)*8
	when little do endian.unchecked_put_u64le(tail[size-8:], count)
	else do endian.unchecked_put_u64be(tail[size-8:], count)
	return size
}

@(private)
initial_sha: sha1.Context

@(init)
prepare_sha :: proc "contextless" () {
	context = runtime.default_context()
	sha1.init(&initial_sha)
}

@(private)
sha1_end :: #force_inline proc(ctx: ^sha1.Context, rest: []u8) -> (hash: [sha1.DIGEST_SIZE]u8) {
	tail: [128]u8
	size := pad_blocks(&tail, rest, ctx.bitlen, false)
	ctx.datalen = 0
	sha1_bytes(ctx, tail[:size])
	#unroll for word, i in ctx.state do endian.unchecked_put_u32be(hash[i*4:], word)
	return
}

@(private)
sha256_end :: #force_inline proc(ctx: ^sha2.Context_256) -> (hash: [sha2.DIGEST_SIZE_256]u8) {
	tail: [128]u8
	rest := ctx.block[:ctx.bitlength] // Counts bytes, despite its name
	size := pad_blocks(&tail, rest, (ctx.length-ctx.bitlength)*8, false)
	ctx.bitlength = 0
	sha256_bytes(ctx, tail[:size])
	#unroll for word, i in ctx.h do endian.unchecked_put_u32be(hash[i*4:], word)
	return
}

Digest :: struct {
	active: Fields,
	size:   u64,
	crc:    u32,
	sha:    sha1.Context,
	sha256: sha2.Context_256,
	md5:    md5.Context,
}

begin :: proc(d: ^Digest, active: Fields) {
	d.active = active
	d.size = 0
	d.crc = 0
	if .SHA1 in active do d.sha = initial_sha
	if .SHA256 in active do sha2.init_256(&d.sha256)
	if .MD5 in active do md5.init(&d.md5)
}

@(private)
feed_chunk :: proc(d: ^Digest, input: []u8) {
	d.size += u64(len(input))
	if .CRC32 in d.active do d.crc = checksum(input, d.crc)
	data := input
	when ODIN_ARCH == .amd64 {
		// A fragmented archive stream may still have a partial block.
		// Only join chains whose next block starts at this byte.
		if len(data) >= 64 && d.active >= {.SHA1, .MD5} && d.sha.is_hw_accelerated && !sha_wide &&
		   d.sha.datalen == 0 && d.md5.datalen == 0 && (.SHA256 not_in d.active || d.sha256.bitlength == 0) {
			n := len(data) / 64
			if .SHA256 in d.active {
				joined_blocks(&d.sha.state, &d.md5.state, &d.sha256.h, raw_data(data), n, true)
				d.sha256.length += u64(n) * 64
			} else {
				joined_blocks(&d.sha.state, &d.md5.state, nil, raw_data(data), n, false)
			}
			d.md5.bitlen += u64(n) * 512
			d.sha.bitlen += u64(n) * 512
			data = data[n*64:]
			if len(data) == 0 do return
		}
	}
	if .SHA1 in d.active do sha1_bytes(&d.sha, data)
	if .SHA256 in d.active do sha256_bytes(&d.sha256, data)
	if .MD5 in d.active {
		when ODIN_ARCH == .amd64 {
			md5_bytes(&d.md5, data)
		} else {
			md5.update(&d.md5, data)
		}
	}
}

finish :: proc(d: ^Digest, out: ^Result) {
	out.size = d.size
	out.known += d.active + {.Size}
	if .CRC32 in d.active do out.crc32 = transmute([4]u8)u32be(d.crc)
	if .SHA1 in d.active do out.sha1 = sha1_end(&d.sha, d.sha.data[:d.sha.datalen])
	if .SHA256 in d.active do out.sha256 = sha256_end(&d.sha256)
	if .MD5 in d.active {
		when ODIN_ARCH == .amd64 {
			out.md5 = md5_end(&d.md5)
		} else {
			md5.final(&d.md5, out.md5[:])
		}
	}
}

feed :: proc(d: ^Digest, bytes: []u8) {
	when ODIN_ARCH == .amd64 {
		if use_kambr && len(bytes) >= 64 && d.active >= {.SHA1, .MD5, .SHA256} {
			// Complete an earlier fragment before entering the
			// whole-block loop. Archive reads can split anywhere.
			first := (-int(d.md5.datalen)) & 63
			if first != 0 do feed_chunk(d, bytes[:first])
			end := first + ((len(bytes) - first) &~ 63)
			if first < end do kambr_blocks(d, bytes[first:end])
			if end < len(bytes) do feed_chunk(d, bytes[end:])
			return
		}
	}
	if len(bytes) <= BLOCK_BYTES || d.active == {.CRC32} || d.active == {.SHA1} ||
	   d.active == {.MD5} || d.active == {.SHA256} {
		feed_chunk(d, bytes)
		return
	}
	for pos := 0; pos < len(bytes); pos += BLOCK_BYTES {
		feed_chunk(d, bytes[pos:min(len(bytes), pos+BLOCK_BYTES)])
	}
}

// Calculate the requested checksums over one buffer.
sum :: proc(data: []u8, wanted: Fields = ALL) -> (result: Result) {
	d: Digest = ---
	begin(&d, wanted)
	feed(&d, data)
	finish(&d, &result)
	return
}

sha1_sum :: proc(data: []u8) -> [sha1.DIGEST_SIZE]u8 {
	ctx := initial_sha
	full := len(data) &~ (sha1.BLOCK_SIZE - 1)
	if full > 0 do sha1_bytes(&ctx, data[:full])
	return sha1_end(&ctx, data[full:])
}
