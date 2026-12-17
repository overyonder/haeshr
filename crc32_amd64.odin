package multidigest

import "base:intrinsics"
import "core:hash"
import x "core:simd/x86"
import "core:sys/info"

// IEEE CRC32 over the stream, using carryless multiplication when
// available. The standard hash handles older hosts.
@(private)
wide_crc: bool

@(private, rodata)
CRC_SHIFTS := [48]u8{
	128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128,
	0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15,
	128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128,
}

@(private)
byte_crc: [256]u32

@(init)
@(private)
prepare_crc :: proc "contextless" () {
	// Up to four bytes, one table lookup per byte costs less than
	// setting up the vector reduction. Use the library polynomial.
	b: [1]u8
	for &code, i in byte_crc {
		b[0] = u8(i)
		code = ~hash.crc32(b[:], max(u32))
	}

	if !(info.cpu_features() >= info.CPU_Features{.ssse3, .sse41, .pclmulqdq, .avx2}) do return
	_, _, ecx, _ := intrinsics.x86_cpuid(7, 0)
	wide_crc = ecx & (1 << 10) != 0
}

@(enable_target_feature="sse2,pclmul,ssse3,sse4.1,avx,avx2,vpclmulqdq")
@(private)
crc_blocks :: proc "contextless" (data: [^]u8, n: int, seed: u32) -> u32 {
	// IEEE folding coefficients at 2048, 1024, 512, 256 and 128 bits.
	k16 :: x.__m256i{0x11542778a, 0x1322d1430, 0x11542778a, 0x1322d1430}
	k8 :: x.__m256i{0x1e88ef372, 0x14a7fe880, 0x1e88ef372, 0x14a7fe880}
	k4 :: x.__m256i{0x154442bd4, 0x1c6e41596, 0x154442bd4, 0x1c6e41596}
	k2 :: x.__m256i{0xf1da05aa, 0x15a546366, 0xf1da05aa, 0x15a546366}
	k1 :: x.__m128i{0x1751997d0, 0xccaa009e}
	// Reflected floor(x^95 / P) and P for the 96 to 32 bit reduction.
	bk :: x.__m128i{transmute(i64)u64(0xb4e5b025f7011641), 0x1db710641}
	@(enable_target_feature="avx,avx2,vpclmulqdq")
	fold :: #force_inline proc "contextless" (a, b, k: x.__m256i) -> x.__m256i {
		lo := x._mm256_clmulepi64_epi128(a, k, 0)
		hi := x._mm256_clmulepi64_epi128(a, k, 0x11)
		return x._mm256_xor_si256(x._mm256_xor_si256(lo, b), hi)
	}
	@(enable_target_feature="avx")
	load :: #force_inline proc "contextless" (p: [^]u8) -> x.__m256i {
		return x._mm256_loadu_si256((^x.__m256i)(p))
	}

	@(enable_target_feature="pclmul,sse2")
	fold128 :: #force_inline proc "contextless" (a, b, k: x.__m128i) -> x.__m128i {
		lo := x._mm_clmulepi64_si128(a, k, 0)
		hi := x._mm_clmulepi64_si128(a, k, 0x11)
		return x._mm_xor_si128(x._mm_xor_si128(lo, b), hi)
	}
	take :: #force_inline proc "contextless" (p: [^]u8) -> x.__m128i {
		return intrinsics.unaligned_load((^x.__m128i)(p))
	}
	p := 16
	state: x.__m128i
	if n >= 64 {
		v: [8]x.__m256i = ---
		#unroll for i in 0 ..< 2 do v[i] = load(data[i*32:])
		v[0] = x._mm256_xor_si256(v[0], x.__m256i{i64(~seed), 0, 0, 0})
		p = 64
		// Fold the largest whole groups, then halve the number of
		// independent streams at each reduction, absorbing the tail.
		if n >= 128 {
			#unroll for i in 2 ..< 4 do v[i] = load(data[i*32:])
			if n >= 512 {
				#unroll for i in 4 ..< 8 do v[i] = load(data[i*32:])
				p = 256
				for ; p <= n-256; p += 256 {
					#unroll for i in 0 ..< 8 do v[i] = fold(v[i], load(data[p+i*32:]), k16)
				}
				#unroll for i in 0 ..< 4 do v[i] = fold(v[i], v[i+4], k8)
			} else {
				p = 128
			}
			for ; p <= n-128; p += 128 {
				#unroll for i in 0 ..< 4 do v[i] = fold(v[i], load(data[p+i*32:]), k8)
			}
			#unroll for i in 0 ..< 2 do v[i] = fold(v[i], v[i+2], k4)
		}
		if p <= n-64 {
			#unroll for i in 0 ..< 2 do v[i] = fold(v[i], load(data[p+i*32:]), k4)
			p += 64
		}
		pair := fold(v[0], v[1], k2)
		if p <= n-32 {
			pair = fold(pair, load(data[p:]), k2)
			p += 32
		}
		low := x._mm256_castsi256_si128(pair)
		top := x._mm256_extracti128_si256(pair, 1)
		state = fold128(low, top, k1)
	} else if n < 16 {
		// Right-align a short message in the 128-bit register, seed
		// included. The overlapping end loads stay within the slice.
		p = n
		crc := x._mm_shuffle_epi8(x.__m128i{i64(~seed), 0}, take(raw_data(&CRC_SHIFTS)[n:]))
		if n >= 8 {
			a := intrinsics.unaligned_load((^u64)(data))
			b := intrinsics.unaligned_load((^u64)(data[n-8:]))
			state = x._mm_xor_si128(crc, x.__m128i{i64(a << uint((16-n)*8)), i64(b)})
		} else {
			a := intrinsics.unaligned_load((^u32)(data))
			b := intrinsics.unaligned_load((^u32)(data[n-4:]))
			state = x._mm_xor_si128(crc, x.__m128i{0, i64(a << uint((8-n)*8)) | i64(b) << 32})
		}
	} else {
		state = x._mm_xor_si128(take(data), x.__m128i{i64(~seed), 0})
	}
	for ; p <= n-16; p += 16 do state = fold128(state, take(data[p:]), k1)
	if p != n {
		// Align the remaining bytes with a load ending at the last
		// valid address. Split the preceding block across this join.
		j := n-p
		left, right := take(raw_data(&CRC_SHIFTS)[j:]), take(raw_data(&CRC_SHIFTS)[j+16:])
		a := x._mm_shuffle_epi8(state, left)
		b := x._mm_blendv_epi8(x._mm_shuffle_epi8(state, right), take(data[n-16:]), right)
		state = fold128(a, b, k1)
	}
	r := x._mm_xor_si128(x._mm_clmulepi64_si128(state, k1, 0x10), x._mm_srli_si128(state, 8))
	q := x._mm_clmulepi64_si128(r, bk, 0)
	t := x._mm_clmulepi64_si128(q, bk, 0x10)
	return ~u32(x._mm_extract_epi32(x._mm_xor_si128(t, r), 2))
}
