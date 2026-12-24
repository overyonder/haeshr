package haeshr

import "core:crypto/legacy/sha1"
import "core:crypto/sha2"
import x "core:simd/x86"
import "core:sys/info"

// Intel's desktop processors before 2021 have AVX2 but no SHA
// instructions. There, one vector register works out the message words
// of two blocks, and the rounds run in integer registers.
@(private)
sha_wide: bool

@(init)
@(private)
prepare_sha_wide :: proc "contextless" () {
	features := info.cpu_features()
	sha_wide = .sha not_in features && features >= info.CPU_Features{.avx2, .bmi1, .bmi2}
}

@(private)
sha1_bytes :: proc(ctx: ^sha1.Context, input: []u8) {
	if !sha_wide {
		sha1.update(ctx, input)
		return
	}
	data := input
	if ctx.datalen != 0 {
		n := copy(ctx.data[ctx.datalen:], data)
		ctx.datalen += u32(n)
		if ctx.datalen != sha1.BLOCK_SIZE do return
		sha1_wide(&ctx.state, &ctx.data[0], 1)
		ctx.bitlen += 512
		data = data[n:]
	}
	blocks := len(data) / sha1.BLOCK_SIZE
	sha1_wide(&ctx.state, raw_data(data), blocks)
	ctx.bitlen += u64(blocks) * 512
	ctx.datalen = u32(copy(ctx.data[:], data[blocks * sha1.BLOCK_SIZE:]))
}

@(private)
sha256_bytes :: proc(ctx: ^sha2.Context_256, input: []u8) {
	if !sha_wide {
		sha2.update(ctx, input)
		return
	}
	data := input
	ctx.length += u64(len(data))
	if ctx.bitlength != 0 {
		n := copy(ctx.block[ctx.bitlength:], data)
		ctx.bitlength += u64(n)
		if ctx.bitlength != sha2.BLOCK_SIZE_256 do return
		sha256_wide(&ctx.h, &ctx.block[0], 1)
		data = data[n:]
	}
	blocks := len(data) / sha2.BLOCK_SIZE_256
	sha256_wide(&ctx.h, raw_data(data), blocks)
	ctx.bitlength = u64(copy(ctx.block[:], data[blocks * sha2.BLOCK_SIZE_256:]))
}

@(private)
ror :: #force_inline proc "contextless" (v: u32, $n: uint) -> u32 {
	return v >> n | v << (32-n)
}

@(enable_target_feature="sse2,avx,avx2")
@(private)
rol_words :: #force_inline proc "contextless" (v: x.__m256i, $n: i32) -> x.__m256i {
	return x._mm256_or_si256(x._mm256_slli_epi32(v, n), x._mm256_srli_epi32(v, 32-n))
}

@(enable_target_feature="sse2,avx,avx2")
@(private)
xor_all :: #force_inline proc "contextless" (a, b, c, d: x.__m256i) -> x.__m256i {
	return x._mm256_xor_si256(x._mm256_xor_si256(a, b), x._mm256_xor_si256(c, d))
}

// Four words from each block, in the byte order of the machine
@(enable_target_feature="sse2,avx,avx2")
@(private)
word_pair :: #force_inline proc "contextless" (first, second: [^]u8) -> x.__m256i {
	swap :: x.__m256i{0x0405060700010203, 0x0c0d0e0f08090a0b, 0x0405060700010203, 0x0c0d0e0f08090a0b}
	return x._mm256_shuffle_epi8(x._mm256_loadu2_m128i((^x.__m128i)(second), (^x.__m128i)(first)), swap)
}

@(enable_target_feature="sse2,avx,avx2,bmi,bmi2")
@(private)
sha256_wide :: proc "contextless" (state: ^[8]u32, data: [^]u8, blocks: int) #no_bounds_check {
	EMPTY :: transmute(i64)u64(0x8080808080808080)
	low  :: x.__m256i{0x0b0a090803020100, EMPTY, 0x0b0a090803020100, EMPTY}
	high :: x.__m256i{EMPTY, 0x0b0a090803020100, EMPTY, 0x0b0a090803020100}

	// Rotates by 17 and 19 and shifts by 10, for two words at a time
	@(enable_target_feature="sse2,avx,avx2")
	spread :: #force_inline proc "contextless" (v: x.__m256i) -> x.__m256i {
		return x._mm256_xor_si256(
			x._mm256_xor_si256(x._mm256_srli_epi64(v, 17), x._mm256_srli_epi64(v, 19)),
			x._mm256_srli_epi32(v, 10))
	}

	for at := 0; at < blocks; at += 2 {
		first := data[at*64:]
		last := at+1 == blocks
		second := last ? first : first[64:]
		w: [16]x.__m256i = ---
		#unroll for i in 0 ..< 4 do w[i] = word_pair(first[i*16:], second[i*16:])
		#unroll for i in 4 ..< 16 {
			a, b, c, d := w[i-4], w[i-3], w[i-2], w[i-1]
			t := x._mm256_alignr_epi8(b, a, 4)
			t = x._mm256_xor_si256(x._mm256_xor_si256(rol_words(t, 25), rol_words(t, 14)), x._mm256_srli_epi32(t, 3))
			sum := x._mm256_add_epi32(x._mm256_add_epi32(a, t), x._mm256_alignr_epi8(d, c, 4))
			sum = x._mm256_add_epi32(sum, x._mm256_shuffle_epi8(spread(x._mm256_shuffle_epi32(d, 0xfa)), low))
			w[i] = x._mm256_add_epi32(sum, x._mm256_shuffle_epi8(spread(x._mm256_shuffle_epi32(sum, 0x50)), high))
		}
		#unroll for i in 0 ..< 16 {
			k := (^x.__m128i)(&KAMBR_ROUNDS[i*4])
			w[i] = x._mm256_add_epi32(w[i], x._mm256_loadu2_m128i(k, k))
		}
		sha256_rounds(state, ([^]u32)(&w))
		if !last do sha256_rounds(state, ([^]u32)(&w)[4:])
	}
}

// Read each word from memory where it's needed. LLVM would otherwise
// load four at once and take them out of the vector one by one.
@(private)
add_word :: asm(sum: u32, w: [^]u32, $offset: i32) -> (r: u32) [sum -> r] {
	add r, [w + offset]
}

// The words of a block lie in every other group of four.
@(private)
with_word :: #force_inline proc "contextless" (sum: u32, w: [^]u32, $i: int) -> u32 {
	return add_word(sum, w, i32((i/4*8 + i%4)*4))
}

@(enable_target_feature="bmi,bmi2")
@(private)
sha256_turn :: #force_inline proc "contextless" (a, b, c, d, e, f, g, h: u32, w: [^]u32, $i: int) -> (u32, u32) {
	// The first two masks never overlap, so each is an addition of its own.
	t := with_word(h, w, i) + (e & f) + (~e & g) + (ror(e, 6) ~ ror(e, 11) ~ ror(e, 25))
	// The next round needs the difference between a and b again.
	return d + t, t + (b ~ ((a ~ b) & (b ~ c))) + (ror(a, 2) ~ ror(a, 13) ~ ror(a, 22))
}

@(enable_target_feature="bmi,bmi2")
@(private)
sha256_eight :: #force_inline proc "contextless" (
	s0, s1, s2, s3, s4, s5, s6, s7: u32, w: [^]u32, $i: int,
) -> (a, b, c, d, e, f, g, h: u32) {
	a, b, c, d, e, f, g, h = s0, s1, s2, s3, s4, s5, s6, s7
	d, h = sha256_turn(a, b, c, d, e, f, g, h, w, i)
	c, g = sha256_turn(h, a, b, c, d, e, f, g, w, i+1)
	b, f = sha256_turn(g, h, a, b, c, d, e, f, w, i+2)
	a, e = sha256_turn(f, g, h, a, b, c, d, e, w, i+3)
	h, d = sha256_turn(e, f, g, h, a, b, c, d, w, i+4)
	g, c = sha256_turn(d, e, f, g, h, a, b, c, w, i+5)
	f, b = sha256_turn(c, d, e, f, g, h, a, b, w, i+6)
	e, a = sha256_turn(b, c, d, e, f, g, h, a, w, i+7)
	return
}

@(enable_target_feature="bmi,bmi2")
@(private)
sha256_rounds :: #force_inline proc "contextless" (state: ^[8]u32, w: [^]u32) {
	a, b, c, d, e, f, g, h := state[0], state[1], state[2], state[3], state[4], state[5], state[6], state[7]
	a, b, c, d, e, f, g, h = sha256_eight(a, b, c, d, e, f, g, h, w, 0)
	a, b, c, d, e, f, g, h = sha256_eight(a, b, c, d, e, f, g, h, w, 8)
	a, b, c, d, e, f, g, h = sha256_eight(a, b, c, d, e, f, g, h, w, 16)
	a, b, c, d, e, f, g, h = sha256_eight(a, b, c, d, e, f, g, h, w, 24)
	a, b, c, d, e, f, g, h = sha256_eight(a, b, c, d, e, f, g, h, w, 32)
	a, b, c, d, e, f, g, h = sha256_eight(a, b, c, d, e, f, g, h, w, 40)
	a, b, c, d, e, f, g, h = sha256_eight(a, b, c, d, e, f, g, h, w, 48)
	a, b, c, d, e, f, g, h = sha256_eight(a, b, c, d, e, f, g, h, w, 56)
	for word, i in ([8]u32{a, b, c, d, e, f, g, h}) do state[i] += word
}

@(enable_target_feature="sse2,avx,avx2,bmi,bmi2")
@(private)
sha1_wide :: proc "contextless" (state: ^[5]u32, data: [^]u8, blocks: int) #no_bounds_check {
	for at := 0; at < blocks; at += 2 {
		first := data[at*64:]
		last := at+1 == blocks
		second := last ? first : first[64:]
		w: [20]x.__m256i = ---
		#unroll for i in 0 ..< 4 do w[i] = word_pair(first[i*16:], second[i*16:])
		#unroll for i in 4 ..< 8 {
			t := xor_all(w[i-4], x._mm256_alignr_epi8(w[i-3], w[i-4], 8), w[i-2], x._mm256_srli_si256(w[i-1], 4))
			// The fourth word needs the first one of the same group.
			w[i] = x._mm256_xor_si256(rol_words(t, 1), rol_words(x._mm256_slli_si256(t, 12), 2))
		}
		// From here, the same words follow from ones twice as far back.
		#unroll for i in 8 ..< 20 {
			w[i] = rol_words(xor_all(x._mm256_alignr_epi8(w[i-1], w[i-2], 8), w[i-4], w[i-7], w[i-8]), 2)
		}
		#unroll for i in 0 ..< 20 {
			keys := [4]i64{0x5a8279995a827999, 0x6ed9eba16ed9eba1, transmute(i64)u64(0x8f1bbcdc8f1bbcdc), transmute(i64)u64(0xca62c1d6ca62c1d6)}
			k := keys[i/5]
			w[i] = x._mm256_add_epi32(w[i], x.__m256i{k, k, k, k})
		}
		sha1_rounds(state, ([^]u32)(&w))
		if !last do sha1_rounds(state, ([^]u32)(&w)[4:])
	}
}

@(enable_target_feature="bmi,bmi2")
@(private)
sha1_turn :: #force_inline proc "contextless" (a, b, c, d, e: u32, w: [^]u32, $i: int) -> (u32, u32) {
	sum := with_word(e, w, i) + ror(a, 27)
	when i/20 == 0 do sum = sum + (b & c) + (~b & d)
	else when i/20 == 2 do sum = sum + (b & c) + (d & (b ~ c))
	else do sum += b ~ c ~ d
	return sum, ror(b, 2)
}

@(enable_target_feature="bmi,bmi2")
@(private)
sha1_five :: #force_inline proc "contextless" (
	s0, s1, s2, s3, s4: u32, w: [^]u32, $i: int,
) -> (a, b, c, d, e: u32) {
	a, b, c, d, e = s0, s1, s2, s3, s4
	e, b = sha1_turn(a, b, c, d, e, w, i)
	d, a = sha1_turn(e, a, b, c, d, w, i+1)
	c, e = sha1_turn(d, e, a, b, c, w, i+2)
	b, d = sha1_turn(c, d, e, a, b, w, i+3)
	a, c = sha1_turn(b, c, d, e, a, w, i+4)
	return
}

@(enable_target_feature="bmi,bmi2")
@(private)
sha1_twenty :: #force_inline proc "contextless" (
	s0, s1, s2, s3, s4: u32, w: [^]u32, $i: int,
) -> (a, b, c, d, e: u32) {
	a, b, c, d, e = sha1_five(s0, s1, s2, s3, s4, w, i)
	a, b, c, d, e = sha1_five(a, b, c, d, e, w, i+5)
	a, b, c, d, e = sha1_five(a, b, c, d, e, w, i+10)
	a, b, c, d, e = sha1_five(a, b, c, d, e, w, i+15)
	return
}

@(enable_target_feature="bmi,bmi2")
@(private)
sha1_rounds :: #force_inline proc "contextless" (state: ^[5]u32, w: [^]u32) {
	a, b, c, d, e := state[0], state[1], state[2], state[3], state[4]
	a, b, c, d, e = sha1_twenty(a, b, c, d, e, w, 0)
	a, b, c, d, e = sha1_twenty(a, b, c, d, e, w, 20)
	a, b, c, d, e = sha1_twenty(a, b, c, d, e, w, 40)
	a, b, c, d, e = sha1_twenty(a, b, c, d, e, w, 60)
	for word, i in ([5]u32{a, b, c, d, e}) do state[i] += word
}
