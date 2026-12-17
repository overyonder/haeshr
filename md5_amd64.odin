package multidigest

import "core:crypto/legacy/md5"

// RFC 1321, sections 3.1–3.4. Carry at most one partial block over
// a read boundary. Send padding through the same transform as data.
@(private)
md5_bytes :: proc(ctx: ^md5.Context, input: []u8) {
	data := input
	if ctx.datalen != 0 {
		n := copy(ctx.data[ctx.datalen:], data)
		ctx.datalen += u32(n)
		if ctx.datalen != md5.BLOCK_SIZE do return
		transform_md5(&ctx.state, &ctx.data[0], 1)
		ctx.bitlen += 512
		data = data[n:]
	}
	blocks := len(data) / md5.BLOCK_SIZE
	if blocks > 0 {
		transform_md5(&ctx.state, raw_data(data), blocks)
		ctx.bitlen += u64(blocks) * 512
	}
	ctx.datalen = u32(copy(ctx.data[:], data[blocks * md5.BLOCK_SIZE:]))
}

@(private)
md5_end :: proc(ctx: ^md5.Context) -> [md5.DIGEST_SIZE]u8 {
	tail: [128]u8
	size := pad_blocks(&tail, ctx.data[:ctx.datalen], ctx.bitlen, true)
	transform_md5(&ctx.state, &tail[0], size/md5.BLOCK_SIZE)
	return transmute([md5.DIGEST_SIZE]u8)ctx.state
}

// Keep the dependency chain in a register. Each turn is an immediate,
// leaving the next message word and the Boolean function independent.
@(private)
md5_sum :: asm(w: u32, p: [^]u8, $offset: i32, $k: u32) -> (r: u32) [w -> r] {
	add r, [p + offset]
	add r, k
}

@(private)
md5_turn :: asm(sum, f, x: u32, $turn: u8) -> (r: u32) [sum -> r] {
	add r, f
	rol r, turn
	add r, x
}

// Keep block state in integer registers across the back edge. Packing
// it into an XMM register here costs four extracts on the next block.
@(private)
md5_add :: asm(value, saved: u32) -> (r: u32) [value -> r] {
	add r, saved
}

// Pair the two *older* inputs. Reassociation here costs a cycle for
// each new word in round three.
@(private)
md5_pair :: asm(y, z: u32) -> (r: u32) [y -> r] {
	xor r, z
}

@(private)
md5_step :: #force_inline proc "contextless" (w, x, y, z: u32, p: [^]u8, $i: int) -> u32 {
	k :: [64]u32{
		0xd76aa478, 0xe8c7b756, 0x242070db, 0xc1bdceee,
		0xf57c0faf, 0x4787c62a, 0xa8304613, 0xfd469501,
		0x698098d8, 0x8b44f7af, 0xffff5bb1, 0x895cd7be,
		0x6b901122, 0xfd987193, 0xa679438e, 0x49b40821,
		0xf61e2562, 0xc040b340, 0x265e5a51, 0xe9b6c7aa,
		0xd62f105d, 0x02441453, 0xd8a1e681, 0xe7d3fbc8,
		0x21e1cde6, 0xc33707d6, 0xf4d50d87, 0x455a14ed,
		0xa9e3e905, 0xfcefa3f8, 0x676f02d9, 0x8d2a4c8a,
		0xfffa3942, 0x8771f681, 0x6d9d6122, 0xfde5380c,
		0xa4beea44, 0x4bdecfa9, 0xf6bb4b60, 0xbebfbc70,
		0x289b7ec6, 0xeaa127fa, 0xd4ef3085, 0x04881d05,
		0xd9d4d039, 0xe6db99e5, 0x1fa27cf8, 0xc4ac5665,
		0xf4292244, 0x432aff97, 0xab9423a7, 0xfc93a039,
		0x655b59c3, 0x8f0ccc92, 0xffeff47d, 0x85845dd1,
		0x6fa87e4f, 0xfe2ce6e0, 0xa3014314, 0x4e0811a1,
		0xf7537e82, 0xbd3af235, 0x2ad7d2bb, 0xeb86d391,
	}
	shift :: [16]u8{7, 12, 17, 22, 5, 9, 14, 20, 4, 11, 16, 23, 6, 10, 15, 21}
	step :: [4]int{1, 5, 3, 7}
	first :: [4]int{0, 1, 5, 0}
	j :: (step[i/16]*i + first[i/16]) % 16
	sum := md5_sum(w, p, i32(4*j), k[i])
	f: u32
	when i < 16 {
		f = z ~ (x & (y ~ z))
	} else when i < 32 {
		// These masks never overlap. Add the part independent of
		// the preceding turn while its result is still in flight.
		sum += y & ~z
		f = z & x
	} else when i < 48 {
		f = md5_pair(y, z) ~ x
	} else {
		f = y ~ (x | ~z)
	}
	return md5_turn(sum, f, x, shift[(i / 16) * 4 + i%4])
}

@(private)
md5_four :: #force_inline proc "contextless" (
	a, b, c, d: u32, p: [^]u8, $i: int,
) -> (w, x, y, z: u32) {
	w = md5_step(a, b, c, d, p, i)
	z = md5_step(d, w, b, c, p, i+1)
	y = md5_step(c, z, w, b, p, i+2)
	x = md5_step(b, y, z, w, p, i+3)
	return
}

@(private)
md5_round :: #force_inline proc "contextless" (
	a, b, c, d: u32, p: [^]u8, $i: int,
) -> (w, x, y, z: u32) {
	w, x, y, z = md5_four(a, b, c, d, p, i)
	w, x, y, z = md5_four(w, x, y, z, p, i+4)
	w, x, y, z = md5_four(w, x, y, z, p, i+8)
	w, x, y, z = md5_four(w, x, y, z, p, i+12)
	return
}

@(private)
transform_md5 :: proc "contextless" (state: ^[4]u32, data: [^]u8, blocks: int) {
	w, x, y, z := state[0], state[1], state[2], state[3]
	for block in 0 ..< blocks {
		w0, x0, y0, z0 := w, x, y, z
		p := data[block * 64:]
		w, x, y, z = md5_round(w, x, y, z, p, 0)
		w, x, y, z = md5_round(w, x, y, z, p, 16)
		w, x, y, z = md5_round(w, x, y, z, p, 32)
		w, x, y, z = md5_round(w, x, y, z, p, 48)
		w, x, y, z = md5_add(w, w0), md5_add(x, x0), md5_add(y, y0), md5_add(z, z0)
	}
	state^ = {w, x, y, z}
}
