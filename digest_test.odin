package haeshr

import "core:crypto/legacy/md5"
import "core:crypto/legacy/sha1"
import "core:crypto/sha2"
import "core:hash"
import "core:sys/info"
import "core:testing"

_ :: info // Only x86-64 asks what the processor has.

reference_digest :: proc(data: []u8) -> (v: Result) {
	v.size, v.known = u64(len(data)), ALL + {.Size}
	v.crc32 = transmute([4]u8)u32be(hash.crc32(data))
	m: md5.Context
	md5.init(&m)
	md5.update(&m, data)
	md5.final(&m, v.md5[:])
	h1: sha1.Context
	sha1.init(&h1)
	sha1.update(&h1, data)
	sha1.final(&h1, v.sha1[:])
	h2: sha2.Context_256
	sha2.init_256(&h2)
	sha2.update(&h2, data)
	sha2.final(&h2, v.sha256[:])
	return
}

// Compare every combination with the standard library, including
// unaligned input and fragments that straddle padding boundaries.
@(test)
digest_agreement :: proc(t: ^testing.T) {
	compare_digests(t)
	when ODIN_ARCH == .amd64 {
		// Once more the way an older processor takes
		if (info.cpu_features() >= info.CPU_Features{.avx2, .bmi1, .bmi2}) {
			wide, kambr := sha_wide, use_kambr
			sha_wide, use_kambr = true, false
			compare_digests(t)
			sha_wide, use_kambr = wide, kambr
		}
	}
}

compare_digests :: proc(t: ^testing.T) {
	data := make([]u8, 2*BLOCK_BYTES + 128)
	defer delete(data)
	for &b, i in data do b = u8((i*157 + i/83) ~ (i>>9))
	for n in 0 ..< 1030 {
		size := n < 1024 ? n : (1+(n-1024)/3)*BLOCK_BYTES + n%3 - 1
		input := data[n%17:][:size]
		all := reference_digest(input)
		testing.expect(t, sha1_sum(input) == all.sha1)
		for mask in 0 ..< 16 {
			fields := transmute(Fields)u8(mask << 1)
			expected := all
			expected.known = fields + {.Size}
			if .CRC32 not_in fields do expected.crc32 = {}
			if .MD5 not_in fields do expected.md5 = {}
			if .SHA1 not_in fields do expected.sha1 = {}
			if .SHA256 not_in fields do expected.sha256 = {}
			d: Digest
			begin(&d, fields)
			for at := 0; at < size; {
				end := min(size, at + 1 + (at*83 + n)%301)
				feed(&d, input[at:end])
				at = end
			}
			result: Result
			finish(&d, &result)
			if !testing.expect(t, result == expected && sum(input, fields) == expected) do return
		}
	}
}

// This machine only takes one of the CRC paths by itself.
when ODIN_ARCH == .amd64 {
	@(test)
	crc_paths :: proc(t: ^testing.T) {
		best := crc_path
		defer crc_path = best
		data: [1100]u8
		for &b, i in data do b = u8((i*157 + i/83) ~ (i>>9))
		for path in Crc_Path.Table ..= best {
			crc_path = path
			for n in 0 ..= 1080 {
				input := data[n%17:][:n]
				if !testing.expect(t, checksum(input, u32(n*7919)) == hash.crc32(input, u32(n*7919))) do return
			}
		}
	}
}
