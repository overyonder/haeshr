package multidigest

import "base:intrinsics"
import x "core:simd/x86"

// Each group advances SHA-1 by 20 rounds and MD5 and SHA-256 by 16.
// Keeping their state independent lets a core issue scalar and vector
// instructions together without staging more data or starting a thread.
@(private)
Round_State :: struct {
	abef, cdgh: x.__m128i,
	block: [4]x.__m128i,
	h0, h1: x.__m128i,
	words: [4]x.__m128i,
	a, b, c, d: u32,
}

@(private = "file", rodata)
// SHA-256 constants, FIPS 180-4 section 4.2.2.
SHA256_K := [64]u32 {
	0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5,
	0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
	0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
	0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
	0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc,
	0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
	0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7,
	0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
	0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
	0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
	0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3,
	0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
	0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5,
	0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
	0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
	0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}

@(enable_target_feature="sse2,ssse3,sse4.1,sha")
@(private)
sha256_quad :: #force_inline proc "contextless" (s: ^Round_State, p: [^]u8, $i: int) {
	endian :: x.__m128i{0x0405060700010203, 0x0c0d0e0f08090a0b}
	j :: i % 4
	when i < 4 {
		word := intrinsics.unaligned_load((^x.__m128i)(p[16*i:]))
		s.block[j] = x._mm_shuffle_epi8(word, endian)
	} else {
		word := x._mm_sha256msg1_epu32(s.block[j], s.block[(j+1)%4])
		part := x._mm_alignr_epi8(s.block[(j+3)%4], s.block[(j+2)%4], 4)
		word = x._mm_add_epi32(word, part)
		s.block[j] = x._mm_sha256msg2_epu32(word, s.block[(j+3)%4])
	}
	tmp := x._mm_add_epi32(s.block[j], intrinsics.unaligned_load((^x.__m128i)(&SHA256_K[i*4])))
	s.cdgh = x._mm_sha256rnds2_epu32(s.cdgh, s.abef, tmp)
	s.abef = x._mm_sha256rnds2_epu32(s.abef, s.cdgh, x._mm_shuffle_epi32(tmp, 0xe))
}

@(enable_target_feature="sse2,ssse3,sse4.1,sha")
@(private)
hash_round :: #force_inline proc "contextless" (s: ^Round_State, p: [^]u8, $i: int, $with_sha256: bool) {
	reverse :: x.__m128i{0x08090a0b0c0d0e0f, 0x0001020304050607}
	j :: i % 4
	when i < 4 {
		w := intrinsics.unaligned_load((^x.__m128i)(p[16*i:]))
		s.words[j] = x._mm_shuffle_epi8(w, reverse)
	} else {
		w := x._mm_sha1msg1_epu32(s.words[j], s.words[(j+1)%4])
		w = x._mm_xor_si128(w, s.words[(j+2)%4])
		s.words[j] = x._mm_sha1msg2_epu32(w, s.words[(j+3)%4])
	}
	when i == 0 do s.h1 = x._mm_add_epi32(s.h1, s.words[j])
	else do s.h1 = x._mm_sha1nexte_epu32(s.h1, s.words[j])
	s.h0, s.h1 = x._mm_sha1rnds4_epu32(s.h0, s.h1, i32(i/5)), s.h0
	when i%5 < 4 {
		k :: i - i/5
		when with_sha256 do sha256_quad(s, p, k)
		s.a, s.b, s.c, s.d = md5_four(s.a, s.b, s.c, s.d, p, k*4)
	}
}

@(enable_target_feature="sse2,ssse3,sse4.1,sha")
@(private)
hash_group :: #force_inline proc "contextless" (s: ^Round_State, p: [^]u8, $i: int, $with_sha256: bool) {
	hash_round(s, p, i, with_sha256)
	hash_round(s, p, i+1, with_sha256)
	hash_round(s, p, i+2, with_sha256)
	hash_round(s, p, i+3, with_sha256)
	hash_round(s, p, i+4, with_sha256)
}

// SHA-NI works on four rounds at a time in vector registers. Run
// the independent MD5 rounds on the integer units alongside it.
@(enable_target_feature="sse2,ssse3,sse4.1,sha")
@(private)
joined_blocks :: proc "contextless" (
	sha: ^[5]u32, md: ^[4]u32, h: ^[8]u32, data: [^]u8, blocks: int, $with_sha256: bool,
) {
	abcd := x._mm_shuffle_epi32(intrinsics.unaligned_load((^x.__m128i)(sha)), 0x1b)
	e := x._mm_set_epi32(i32(sha[4]), 0, 0, 0)
	s: Round_State
	when with_sha256 {
		first := x._mm_shuffle_epi32(intrinsics.unaligned_load((^x.__m128i)(&h[0])), 0xb1)
		second := x._mm_shuffle_epi32(intrinsics.unaligned_load((^x.__m128i)(&h[4])), 0x1b)
		s.abef = x._mm_alignr_epi8(first, second, 8)
		s.cdgh = x._mm_blend_epi16(second, first, 0xf0)
	}
	s.a, s.b, s.c, s.d = md[0], md[1], md[2], md[3]
	for block in 0 ..< blocks {
		p := data[block * 64:]
		s.h0, s.h1 = abcd, e
		save := s
		hash_group(&s, p, 0, with_sha256)
		hash_group(&s, p, 5, with_sha256)
		hash_group(&s, p, 10, with_sha256)
		hash_group(&s, p, 15, with_sha256)
		abcd = x._mm_add_epi32(save.h0, s.h0)
		e = x._mm_sha1nexte_epu32(s.h1, save.h1)
		when with_sha256 {
			s.abef = x._mm_add_epi32(s.abef, save.abef)
			s.cdgh = x._mm_add_epi32(s.cdgh, save.cdgh)
		}
		s.a, s.b = md5_add(s.a, save.a), md5_add(s.b, save.b)
		s.c, s.d = md5_add(s.c, save.c), md5_add(s.d, save.d)
	}
	when with_sha256 {
		first = x._mm_shuffle_epi32(s.abef, 0x1b)
		second = x._mm_shuffle_epi32(s.cdgh, 0xb1)
		intrinsics.unaligned_store((^x.__m128i)(&h[0]), x._mm_blend_epi16(first, second, 0xf0))
		intrinsics.unaligned_store((^x.__m128i)(&h[4]), x._mm_alignr_epi8(second, first, 8))
	}
	md^ = {s.a, s.b, s.c, s.d}
	intrinsics.unaligned_store((^x.__m128i)(sha), x._mm_shuffle_epi32(abcd, 0x1b))
	sha[4] = u32(x._mm_extract_epi32(e, 3))
}
