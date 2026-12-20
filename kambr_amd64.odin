// Generated from Kambr demo/haeshr/haeshr.kambr by generate.sh.
package haeshr

@(private, rodata)
KAMBR_ROUNDS := [68]u32{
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
	0x751997d0, 1, 0xccaa009e, 0,
}

@(private, rodata)
KAMBR_REDUCTION := [8]u32{
	0x751997d0, 1, 0xccaa009e, 0,
	0xf7011641, 0xb4e5b025, 0xdb710641, 1,
}

@(private)
kambr_compress :: asm(
	data: [^]u8, words: i32, chain: ^[24]u32,
	constants: ^[68]u32, swap: ^#simd[16]u8,
) [#volatile, #clobber memory] {
	movdqu %xmm1, [chain + 80]
	movdqu %xmm2, [chain + 16]
	movdqu %xmm3, [chain + 32]
	movdqu %xmm4, [chain + 48]
	movdqu %xmm5, [chain + 64]
	mov %r10d, 0
	cmp %r10d, words
	jge .done
	mov %eax, [chain + 0]
	mov %ebx, [chain + 4]
	mov %r11d, [chain + 8]
	mov %r12d, [chain + 12]
.loop:
	add %eax, [data + %r10*4 + 0]
	movdqu %xmm6, [constants + 256]
	add %eax, -680876936
	movdqu %xmm7, [data + %r10*4 + 0]
	mov %r13d, %ebx
	and %r13d, %r11d
	pxor %xmm1, %xmm7
	andn %r14d, %ebx, %r12d
	or %r13d, %r14d
	movdqa %xmm8, %xmm1
	add %eax, %r13d
	pclmulqdq %xmm8, %xmm6, 0
	rol %eax, 7
	add %eax, %ebx
	pclmulqdq %xmm1, %xmm6, 17
	add %r12d, [data + %r10*4 + 4]
	add %r12d, -389564586
	pxor %xmm8, %xmm1
	mov %r13d, %eax
	and %r13d, %ebx
	pshufb %xmm7, [swap]
	andn %r14d, %eax, %r11d
	pshufd %xmm1, %xmm7, 27
	or %r13d, %r14d
	add %r12d, %r13d
	paddd %xmm3, %xmm1
	rol %r12d, 12
	add %r12d, %eax
	movdqa %xmm9, %xmm2
	add %r11d, [data + %r10*4 + 8]
	add %r11d, 606105819
	sha1rnds4 %xmm9, %xmm3, 0
	mov %r13d, %r12d
	movdqu %xmm3, [constants + 0]
	and %r13d, %eax
	andn %r14d, %r12d, %ebx
	paddd %xmm3, %xmm7
	or %r13d, %r14d
	add %r11d, %r13d
	movdqa %xmm0, %xmm3
	rol %r11d, 17
	sha256rnds2 %xmm5, %xmm4
	add %r11d, %r12d
	add %ebx, [data + %r10*4 + 12]
	pshufd %xmm0, %xmm3, 14
	add %ebx, -1044525330
	mov %r13d, %r11d
	sha256rnds2 %xmm4, %xmm5
	and %r13d, %r12d
	andn %r14d, %r11d, %eax
	movdqu %xmm3, [data + %r10*4 + 16]
	or %r13d, %r14d
	pxor %xmm8, %xmm3
	add %ebx, %r13d
	rol %ebx, 22
	movdqa %xmm10, %xmm8
	add %ebx, %r11d
	add %eax, [data + %r10*4 + 16]
	pclmulqdq %xmm10, %xmm6, 0
	add %eax, -176418897
	mov %r13d, %ebx
	pclmulqdq %xmm8, %xmm6, 17
	and %r13d, %r11d
	pxor %xmm10, %xmm8
	andn %r14d, %ebx, %r12d
	or %r13d, %r14d
	pshufb %xmm3, [swap]
	add %eax, %r13d
	rol %eax, 7
	pshufd %xmm8, %xmm3, 27
	add %eax, %ebx
	sha1nexte %xmm2, %xmm8
	add %r12d, [data + %r10*4 + 20]
	add %r12d, 1200080426
	movdqa %xmm11, %xmm9
	mov %r13d, %eax
	and %r13d, %ebx
	sha1rnds4 %xmm11, %xmm2, 0
	andn %r14d, %eax, %r11d
	or %r13d, %r14d
	movdqu %xmm2, [constants + 16]
	add %r12d, %r13d
	paddd %xmm2, %xmm3
	rol %r12d, 12
	add %r12d, %eax
	movdqa %xmm0, %xmm2
	add %r11d, [data + %r10*4 + 24]
	add %r11d, -1473231341
	sha256rnds2 %xmm5, %xmm4
	mov %r13d, %r12d
	and %r13d, %eax
	pshufd %xmm0, %xmm2, 14
	andn %r14d, %r12d, %ebx
	sha256rnds2 %xmm4, %xmm5
	or %r13d, %r14d
	add %r11d, %r13d
	movdqu %xmm2, [data + %r10*4 + 32]
	rol %r11d, 17
	add %r11d, %r12d
	pxor %xmm10, %xmm2
	add %ebx, [data + %r10*4 + 28]
	movdqa %xmm12, %xmm10
	add %ebx, -45705983
	mov %r13d, %r11d
	pclmulqdq %xmm12, %xmm6, 0
	and %r13d, %r12d
	andn %r14d, %r11d, %eax
	pclmulqdq %xmm10, %xmm6, 17
	or %r13d, %r14d
	add %ebx, %r13d
	pxor %xmm12, %xmm10
	rol %ebx, 22
	pshufb %xmm2, [swap]
	add %ebx, %r11d
	add %eax, [data + %r10*4 + 32]
	pshufd %xmm10, %xmm2, 27
	add %eax, 1770035416
	mov %r13d, %ebx
	sha1nexte %xmm9, %xmm10
	and %r13d, %r11d
	andn %r14d, %ebx, %r12d
	movdqa %xmm13, %xmm11
	or %r13d, %r14d
	sha1rnds4 %xmm13, %xmm9, 0
	add %eax, %r13d
	rol %eax, 7
	movdqu %xmm9, [constants + 32]
	add %eax, %ebx
	add %r12d, [data + %r10*4 + 36]
	paddd %xmm9, %xmm2
	add %r12d, -1958414417
	movdqa %xmm0, %xmm9
	mov %r13d, %eax
	and %r13d, %ebx
	sha256rnds2 %xmm5, %xmm4
	andn %r14d, %eax, %r11d
	or %r13d, %r14d
	pshufd %xmm0, %xmm9, 14
	add %r12d, %r13d
	rol %r12d, 12
	sha256rnds2 %xmm4, %xmm5
	add %r12d, %eax
	movdqu %xmm9, [data + %r10*4 + 48]
	add %r11d, [data + %r10*4 + 40]
	add %r11d, -42063
	pxor %xmm12, %xmm9
	mov %r13d, %r12d
	and %r13d, %eax
	movdqa %xmm14, %xmm12
	andn %r14d, %r12d, %ebx
	or %r13d, %r14d
	pclmulqdq %xmm14, %xmm6, 0
	add %r11d, %r13d
	movdqa %xmm15, %xmm12
	rol %r11d, 17
	add %r11d, %r12d
	pclmulqdq %xmm15, %xmm6, 17
	add %ebx, [data + %r10*4 + 44]
	add %ebx, -1990404162
	pxor %xmm14, %xmm15
	mov %r13d, %r11d
	pshufb %xmm9, [swap]
	and %r13d, %r12d
	andn %r14d, %r11d, %eax
	pshufd %xmm6, %xmm9, 27
	or %r13d, %r14d
	add %ebx, %r13d
	sha1nexte %xmm11, %xmm6
	rol %ebx, 22
	add %ebx, %r11d
	movdqa %xmm15, %xmm13
	add %eax, [data + %r10*4 + 48]
	sha1rnds4 %xmm15, %xmm11, 0
	add %eax, 1804603682
	mov %r13d, %ebx
	movdqu %xmm11, [constants + 48]
	and %r13d, %r11d
	andn %r14d, %ebx, %r12d
	paddd %xmm11, %xmm9
	or %r13d, %r14d
	add %eax, %r13d
	movdqa %xmm0, %xmm11
	rol %eax, 7
	sha256rnds2 %xmm5, %xmm4
	add %eax, %ebx
	add %r12d, [data + %r10*4 + 52]
	pshufd %xmm0, %xmm11, 14
	add %r12d, -40341101
	mov %r13d, %eax
	sha256rnds2 %xmm4, %xmm5
	and %r13d, %ebx
	andn %r14d, %eax, %r11d
	sha1msg1 %xmm1, %xmm8
	or %r13d, %r14d
	pxor %xmm1, %xmm10
	add %r12d, %r13d
	rol %r12d, 12
	sha1msg2 %xmm1, %xmm6
	add %r12d, %eax
	add %r11d, [data + %r10*4 + 56]
	sha1nexte %xmm13, %xmm1
	add %r11d, -1502002290
	movdqa %xmm11, %xmm15
	mov %r13d, %r12d
	and %r13d, %eax
	sha1rnds4 %xmm11, %xmm13, 0
	andn %r14d, %r12d, %ebx
	or %r13d, %r14d
	sha1msg1 %xmm8, %xmm10
	add %r11d, %r13d
	rol %r11d, 17
	pxor %xmm8, %xmm6
	add %r11d, %r12d
	sha1msg2 %xmm8, %xmm1
	add %ebx, [data + %r10*4 + 60]
	add %ebx, 1236535329
	sha1nexte %xmm15, %xmm8
	mov %r13d, %r11d
	and %r13d, %r12d
	movdqa %xmm13, %xmm11
	andn %r14d, %r11d, %eax
	or %r13d, %r14d
	sha1rnds4 %xmm13, %xmm15, 1
	add %ebx, %r13d
	sha256msg1 %xmm7, %xmm3
	rol %ebx, 22
	add %ebx, %r11d
	movdqa %xmm15, %xmm9
	add %eax, [data + %r10*4 + 4]
	add %eax, -165796510
	palignr %xmm15, %xmm2, 4
	andn %r13d, %r12d, %r11d
	paddd %xmm7, %xmm15
	add %eax, %r13d
	mov %r13d, %r12d
	sha256msg2 %xmm7, %xmm9
	and %r13d, %ebx
	add %eax, %r13d
	movdqu %xmm15, [constants + 64]
	rol %eax, 5
	add %eax, %ebx
	paddd %xmm15, %xmm7
	add %r12d, [data + %r10*4 + 24]
	movdqa %xmm0, %xmm15
	add %r12d, -1069501632
	andn %r13d, %r11d, %ebx
	sha256rnds2 %xmm5, %xmm4
	add %r12d, %r13d
	mov %r13d, %r11d
	pshufd %xmm0, %xmm15, 14
	and %r13d, %eax
	add %r12d, %r13d
	sha256rnds2 %xmm4, %xmm5
	rol %r12d, 9
	sha1msg1 %xmm10, %xmm6
	add %r12d, %eax
	add %r11d, [data + %r10*4 + 44]
	pxor %xmm10, %xmm1
	add %r11d, 643717713
	andn %r13d, %ebx, %eax
	sha1msg2 %xmm10, %xmm8
	add %r11d, %r13d
	sha1nexte %xmm11, %xmm10
	mov %r13d, %ebx
	and %r13d, %r12d
	movdqa %xmm15, %xmm13
	add %r11d, %r13d
	rol %r11d, 14
	sha1rnds4 %xmm15, %xmm11, 1
	add %r11d, %r12d
	add %ebx, [data + %r10*4 + 0]
	sha256msg1 %xmm3, %xmm2
	add %ebx, -373897302
	movdqa %xmm11, %xmm7
	andn %r13d, %eax, %r12d
	add %ebx, %r13d
	palignr %xmm11, %xmm9, 4
	mov %r13d, %eax
	and %r13d, %r11d
	paddd %xmm3, %xmm11
	add %ebx, %r13d
	rol %ebx, 20
	sha256msg2 %xmm3, %xmm7
	add %ebx, %r11d
	movdqu %xmm11, [constants + 80]
	add %eax, [data + %r10*4 + 20]
	add %eax, -701558691
	paddd %xmm11, %xmm3
	andn %r13d, %r12d, %r11d
	add %eax, %r13d
	movdqa %xmm0, %xmm11
	mov %r13d, %r12d
	sha256rnds2 %xmm5, %xmm4
	and %r13d, %ebx
	add %eax, %r13d
	pshufd %xmm0, %xmm11, 14
	rol %eax, 5
	add %eax, %ebx
	sha256rnds2 %xmm4, %xmm5
	add %r12d, [data + %r10*4 + 40]
	add %r12d, 38016083
	sha1msg1 %xmm6, %xmm1
	andn %r13d, %r11d, %ebx
	pxor %xmm6, %xmm8
	add %r12d, %r13d
	mov %r13d, %r11d
	sha1msg2 %xmm6, %xmm10
	and %r13d, %eax
	add %r12d, %r13d
	sha1nexte %xmm13, %xmm6
	rol %r12d, 9
	add %r12d, %eax
	movdqa %xmm11, %xmm15
	add %r11d, [data + %r10*4 + 60]
	sha1rnds4 %xmm11, %xmm13, 1
	add %r11d, -660478335
	andn %r13d, %ebx, %eax
	sha256msg1 %xmm2, %xmm9
	add %r11d, %r13d
	mov %r13d, %ebx
	movdqa %xmm13, %xmm3
	and %r13d, %r12d
	palignr %xmm13, %xmm7, 4
	add %r11d, %r13d
	rol %r11d, 14
	paddd %xmm2, %xmm13
	add %r11d, %r12d
	add %ebx, [data + %r10*4 + 16]
	sha256msg2 %xmm2, %xmm3
	add %ebx, -405537848
	andn %r13d, %eax, %r12d
	movdqu %xmm13, [constants + 96]
	add %ebx, %r13d
	paddd %xmm13, %xmm2
	mov %r13d, %eax
	and %r13d, %r11d
	movdqa %xmm0, %xmm13
	add %ebx, %r13d
	rol %ebx, 20
	sha256rnds2 %xmm5, %xmm4
	add %ebx, %r11d
	add %eax, [data + %r10*4 + 36]
	pshufd %xmm0, %xmm13, 14
	add %eax, 568446438
	sha256rnds2 %xmm4, %xmm5
	andn %r13d, %r12d, %r11d
	add %eax, %r13d
	sha1msg1 %xmm1, %xmm8
	mov %r13d, %r12d
	and %r13d, %ebx
	pxor %xmm1, %xmm10
	add %eax, %r13d
	rol %eax, 5
	sha1msg2 %xmm1, %xmm6
	add %eax, %ebx
	sha1nexte %xmm15, %xmm1
	add %r12d, [data + %r10*4 + 56]
	add %r12d, -1019803690
	movdqa %xmm13, %xmm11
	andn %r13d, %r11d, %ebx
	add %r12d, %r13d
	sha1rnds4 %xmm13, %xmm15, 1
	mov %r13d, %r11d
	sha256msg1 %xmm9, %xmm7
	and %r13d, %eax
	add %r12d, %r13d
	movdqa %xmm15, %xmm2
	rol %r12d, 9
	add %r12d, %eax
	palignr %xmm15, %xmm3, 4
	add %r11d, [data + %r10*4 + 12]
	add %r11d, -187363961
	paddd %xmm9, %xmm15
	andn %r13d, %ebx, %eax
	sha256msg2 %xmm9, %xmm2
	add %r11d, %r13d
	mov %r13d, %ebx
	movdqu %xmm15, [constants + 112]
	and %r13d, %r12d
	add %r11d, %r13d
	paddd %xmm15, %xmm9
	rol %r11d, 14
	add %r11d, %r12d
	movdqa %xmm0, %xmm15
	add %ebx, [data + %r10*4 + 32]
	sha256rnds2 %xmm5, %xmm4
	add %ebx, 1163531501
	andn %r13d, %eax, %r12d
	pshufd %xmm0, %xmm15, 14
	add %ebx, %r13d
	mov %r13d, %eax
	sha256rnds2 %xmm4, %xmm5
	and %r13d, %r11d
	sha1msg1 %xmm8, %xmm10
	add %ebx, %r13d
	rol %ebx, 20
	pxor %xmm8, %xmm6
	add %ebx, %r11d
	add %eax, [data + %r10*4 + 52]
	sha1msg2 %xmm8, %xmm1
	add %eax, -1444681467
	andn %r13d, %r12d, %r11d
	sha1nexte %xmm11, %xmm8
	add %eax, %r13d
	movdqa %xmm15, %xmm13
	mov %r13d, %r12d
	and %r13d, %ebx
	sha1rnds4 %xmm15, %xmm11, 1
	add %eax, %r13d
	rol %eax, 5
	sha1msg1 %xmm10, %xmm6
	add %eax, %ebx
	add %r12d, [data + %r10*4 + 8]
	pxor %xmm10, %xmm1
	add %r12d, -51403784
	sha1msg2 %xmm10, %xmm8
	andn %r13d, %r11d, %ebx
	add %r12d, %r13d
	sha1nexte %xmm13, %xmm10
	mov %r13d, %r11d
	and %r13d, %eax
	movdqa %xmm11, %xmm15
	add %r12d, %r13d
	sha1rnds4 %xmm11, %xmm13, 2
	rol %r12d, 9
	add %r12d, %eax
	sha256msg1 %xmm7, %xmm3
	add %r11d, [data + %r10*4 + 28]
	add %r11d, 1735328473
	movdqa %xmm13, %xmm9
	andn %r13d, %ebx, %eax
	add %r11d, %r13d
	palignr %xmm13, %xmm2, 4
	mov %r13d, %ebx
	paddd %xmm7, %xmm13
	and %r13d, %r12d
	add %r11d, %r13d
	sha256msg2 %xmm7, %xmm9
	rol %r11d, 14
	add %r11d, %r12d
	movdqu %xmm13, [constants + 128]
	add %ebx, [data + %r10*4 + 48]
	add %ebx, -1926607734
	paddd %xmm13, %xmm7
	andn %r13d, %eax, %r12d
	movdqa %xmm0, %xmm13
	add %ebx, %r13d
	mov %r13d, %eax
	sha256rnds2 %xmm5, %xmm4
	and %r13d, %r11d
	add %ebx, %r13d
	pshufd %xmm0, %xmm13, 14
	rol %ebx, 20
	sha256rnds2 %xmm4, %xmm5
	add %ebx, %r11d
	add %eax, [data + %r10*4 + 20]
	sha1msg1 %xmm6, %xmm1
	add %eax, -378558
	mov %r13d, %r11d
	pxor %xmm6, %xmm8
	xor %r13d, %r12d
	xor %r13d, %ebx
	sha1msg2 %xmm6, %xmm10
	add %eax, %r13d
	sha1nexte %xmm15, %xmm6
	rol %eax, 4
	add %eax, %ebx
	movdqa %xmm13, %xmm11
	add %r12d, [data + %r10*4 + 32]
	add %r12d, -2022574463
	sha1rnds4 %xmm13, %xmm15, 2
	mov %r13d, %ebx
	xor %r13d, %r11d
	sha256msg1 %xmm3, %xmm2
	xor %r13d, %eax
	movdqa %xmm15, %xmm7
	add %r12d, %r13d
	rol %r12d, 11
	palignr %xmm15, %xmm9, 4
	add %r12d, %eax
	add %r11d, [data + %r10*4 + 44]
	paddd %xmm3, %xmm15
	add %r11d, 1839030562
	sha256msg2 %xmm3, %xmm7
	mov %r13d, %eax
	xor %r13d, %ebx
	movdqu %xmm15, [constants + 144]
	xor %r13d, %r12d
	add %r11d, %r13d
	paddd %xmm15, %xmm3
	rol %r11d, 16
	add %r11d, %r12d
	movdqa %xmm0, %xmm15
	add %ebx, [data + %r10*4 + 56]
	sha256rnds2 %xmm5, %xmm4
	add %ebx, -35309556
	mov %r13d, %r12d
	pshufd %xmm0, %xmm15, 14
	xor %r13d, %eax
	xor %r13d, %r11d
	sha256rnds2 %xmm4, %xmm5
	add %ebx, %r13d
	rol %ebx, 23
	sha1msg1 %xmm1, %xmm8
	add %ebx, %r11d
	pxor %xmm1, %xmm10
	add %eax, [data + %r10*4 + 4]
	add %eax, -1530992060
	sha1msg2 %xmm1, %xmm6
	mov %r13d, %r11d
	xor %r13d, %r12d
	sha1nexte %xmm11, %xmm1
	xor %r13d, %ebx
	add %eax, %r13d
	movdqa %xmm15, %xmm13
	rol %eax, 4
	sha1rnds4 %xmm15, %xmm11, 2
	add %eax, %ebx
	add %r12d, [data + %r10*4 + 16]
	sha256msg1 %xmm2, %xmm9
	add %r12d, 1272893353
	mov %r13d, %ebx
	movdqa %xmm11, %xmm3
	xor %r13d, %r11d
	palignr %xmm11, %xmm7, 4
	xor %r13d, %eax
	add %r12d, %r13d
	paddd %xmm2, %xmm11
	rol %r12d, 11
	add %r12d, %eax
	sha256msg2 %xmm2, %xmm3
	add %r11d, [data + %r10*4 + 28]
	add %r11d, -155497632
	movdqu %xmm11, [constants + 160]
	mov %r13d, %eax
	paddd %xmm11, %xmm2
	xor %r13d, %ebx
	xor %r13d, %r12d
	movdqa %xmm0, %xmm11
	add %r11d, %r13d
	rol %r11d, 16
	sha256rnds2 %xmm5, %xmm4
	add %r11d, %r12d
	add %ebx, [data + %r10*4 + 40]
	pshufd %xmm0, %xmm11, 14
	add %ebx, -1094730640
	sha256rnds2 %xmm4, %xmm5
	mov %r13d, %r12d
	xor %r13d, %eax
	sha1msg1 %xmm8, %xmm10
	xor %r13d, %r11d
	add %ebx, %r13d
	pxor %xmm8, %xmm6
	rol %ebx, 23
	sha1msg2 %xmm8, %xmm1
	add %ebx, %r11d
	add %eax, [data + %r10*4 + 52]
	sha1nexte %xmm13, %xmm8
	add %eax, 681279174
	mov %r13d, %r11d
	movdqa %xmm11, %xmm15
	xor %r13d, %r12d
	xor %r13d, %ebx
	sha1rnds4 %xmm11, %xmm13, 2
	add %eax, %r13d
	sha256msg1 %xmm9, %xmm7
	rol %eax, 4
	add %eax, %ebx
	movdqa %xmm13, %xmm2
	add %r12d, [data + %r10*4 + 0]
	add %r12d, -358537222
	palignr %xmm13, %xmm3, 4
	mov %r13d, %ebx
	xor %r13d, %r11d
	paddd %xmm9, %xmm13
	xor %r13d, %eax
	sha256msg2 %xmm9, %xmm2
	add %r12d, %r13d
	rol %r12d, 11
	movdqu %xmm13, [constants + 176]
	add %r12d, %eax
	add %r11d, [data + %r10*4 + 12]
	paddd %xmm13, %xmm9
	add %r11d, -722521979
	movdqa %xmm0, %xmm13
	mov %r13d, %eax
	xor %r13d, %ebx
	sha256rnds2 %xmm5, %xmm4
	xor %r13d, %r12d
	add %r11d, %r13d
	pshufd %xmm0, %xmm13, 14
	rol %r11d, 16
	add %r11d, %r12d
	sha256rnds2 %xmm4, %xmm5
	add %ebx, [data + %r10*4 + 24]
	sha1msg1 %xmm10, %xmm6
	add %ebx, 76029189
	mov %r13d, %r12d
	pxor %xmm10, %xmm1
	xor %r13d, %eax
	xor %r13d, %r11d
	sha1msg2 %xmm10, %xmm8
	add %ebx, %r13d
	rol %ebx, 23
	sha1nexte %xmm15, %xmm10
	add %ebx, %r11d
	movdqa %xmm13, %xmm11
	add %eax, [data + %r10*4 + 36]
	add %eax, -640364487
	sha1rnds4 %xmm13, %xmm15, 2
	mov %r13d, %r11d
	xor %r13d, %r12d
	sha1msg1 %xmm6, %xmm1
	xor %r13d, %ebx
	pxor %xmm6, %xmm8
	add %eax, %r13d
	rol %eax, 4
	sha1msg2 %xmm6, %xmm10
	add %eax, %ebx
	add %r12d, [data + %r10*4 + 48]
	sha1nexte %xmm11, %xmm6
	add %r12d, -421815835
	mov %r13d, %ebx
	movdqa %xmm15, %xmm13
	xor %r13d, %r11d
	sha1rnds4 %xmm15, %xmm11, 3
	xor %r13d, %eax
	add %r12d, %r13d
	sha256msg1 %xmm7, %xmm3
	rol %r12d, 11
	add %r12d, %eax
	movdqa %xmm11, %xmm9
	add %r11d, [data + %r10*4 + 60]
	add %r11d, 530742520
	palignr %xmm11, %xmm2, 4
	mov %r13d, %eax
	paddd %xmm7, %xmm11
	xor %r13d, %ebx
	xor %r13d, %r12d
	sha256msg2 %xmm7, %xmm9
	add %r11d, %r13d
	rol %r11d, 16
	movdqu %xmm11, [constants + 192]
	add %r11d, %r12d
	paddd %xmm11, %xmm7
	add %ebx, [data + %r10*4 + 8]
	add %ebx, -995338651
	movdqa %xmm0, %xmm11
	mov %r13d, %r12d
	xor %r13d, %eax
	sha256rnds2 %xmm5, %xmm4
	xor %r13d, %r11d
	add %ebx, %r13d
	pshufd %xmm0, %xmm11, 14
	rol %ebx, 23
	sha256rnds2 %xmm4, %xmm5
	add %ebx, %r11d
	add %eax, [data + %r10*4 + 0]
	sha1msg1 %xmm1, %xmm8
	add %eax, -198630845
	andn %r13d, %ebx, %r12d
	pxor %xmm1, %xmm10
	xor %r13d, %r11d
	sub %eax, %r13d
	sha1msg2 %xmm1, %xmm6
	rol %eax, 6
	sha1nexte %xmm13, %xmm1
	add %eax, %ebx
	add %r12d, [data + %r10*4 + 28]
	movdqa %xmm11, %xmm15
	add %r12d, 1126891414
	andn %r13d, %eax, %r11d
	sha1rnds4 %xmm11, %xmm13, 3
	xor %r13d, %ebx
	sub %r12d, %r13d
	sha256msg1 %xmm3, %xmm2
	rol %r12d, 10
	movdqa %xmm13, %xmm7
	add %r12d, %eax
	add %r11d, [data + %r10*4 + 56]
	palignr %xmm13, %xmm9, 4
	add %r11d, -1416354906
	andn %r13d, %r12d, %ebx
	paddd %xmm3, %xmm13
	xor %r13d, %eax
	sha256msg2 %xmm3, %xmm7
	sub %r11d, %r13d
	rol %r11d, 15
	movdqu %xmm13, [constants + 208]
	add %r11d, %r12d
	add %ebx, [data + %r10*4 + 20]
	paddd %xmm13, %xmm3
	add %ebx, -57434056
	andn %r13d, %r11d, %eax
	movdqa %xmm0, %xmm13
	xor %r13d, %r12d
	sha256rnds2 %xmm5, %xmm4
	sub %ebx, %r13d
	rol %ebx, 21
	pshufd %xmm0, %xmm13, 14
	add %ebx, %r11d
	add %eax, [data + %r10*4 + 48]
	sha256rnds2 %xmm4, %xmm5
	add %eax, 1700485570
	andn %r13d, %ebx, %r12d
	sha1msg1 %xmm8, %xmm10
	xor %r13d, %r11d
	pxor %xmm8, %xmm6
	sub %eax, %r13d
	rol %eax, 6
	sha1msg2 %xmm8, %xmm1
	add %eax, %ebx
	add %r12d, [data + %r10*4 + 12]
	sha1nexte %xmm15, %xmm8
	add %r12d, -1894986607
	movdqa %xmm13, %xmm11
	andn %r13d, %eax, %r11d
	xor %r13d, %ebx
	sha1rnds4 %xmm13, %xmm15, 3
	sub %r12d, %r13d
	rol %r12d, 10
	sha256msg1 %xmm2, %xmm9
	add %r12d, %eax
	add %r11d, [data + %r10*4 + 40]
	movdqa %xmm15, %xmm3
	add %r11d, -1051524
	palignr %xmm15, %xmm7, 4
	andn %r13d, %r12d, %ebx
	xor %r13d, %eax
	paddd %xmm2, %xmm15
	sub %r11d, %r13d
	rol %r11d, 15
	sha256msg2 %xmm2, %xmm3
	add %r11d, %r12d
	add %ebx, [data + %r10*4 + 4]
	movdqu %xmm15, [constants + 224]
	add %ebx, -2054922800
	paddd %xmm15, %xmm2
	andn %r13d, %r11d, %eax
	xor %r13d, %r12d
	movdqa %xmm0, %xmm15
	sub %ebx, %r13d
	rol %ebx, 21
	sha256rnds2 %xmm5, %xmm4
	add %ebx, %r11d
	pshufd %xmm0, %xmm15, 14
	add %eax, [data + %r10*4 + 32]
	add %eax, 1873313358
	sha256rnds2 %xmm4, %xmm5
	andn %r13d, %ebx, %r12d
	xor %r13d, %r11d
	sha1msg1 %xmm10, %xmm6
	sub %eax, %r13d
	rol %eax, 6
	pxor %xmm10, %xmm1
	add %eax, %ebx
	sha1msg2 %xmm10, %xmm8
	add %r12d, [data + %r10*4 + 60]
	add %r12d, -30611745
	sha1nexte %xmm11, %xmm10
	andn %r13d, %eax, %r11d
	xor %r13d, %ebx
	movdqa %xmm15, %xmm13
	sub %r12d, %r13d
	rol %r12d, 10
	sha1rnds4 %xmm15, %xmm11, 3
	add %r12d, %eax
	sha256msg1 %xmm9, %xmm7
	add %r11d, [data + %r10*4 + 24]
	add %r11d, -1560198381
	movdqa %xmm7, %xmm2
	andn %r13d, %r12d, %ebx
	xor %r13d, %eax
	palignr %xmm7, %xmm3, 4
	sub %r11d, %r13d
	paddd %xmm9, %xmm7
	rol %r11d, 15
	add %r11d, %r12d
	sha256msg2 %xmm9, %xmm2
	add %ebx, [data + %r10*4 + 52]
	add %ebx, 1309151648
	movdqu %xmm2, [constants + 240]
	andn %r13d, %r11d, %eax
	xor %r13d, %r12d
	paddd %xmm9, %xmm2
	sub %ebx, %r13d
	movdqa %xmm0, %xmm9
	rol %ebx, 21
	add %ebx, %r11d
	sha256rnds2 %xmm5, %xmm4
	add %eax, [data + %r10*4 + 16]
	add %eax, -145523071
	pshufd %xmm0, %xmm9, 14
	andn %r13d, %ebx, %r12d
	xor %r13d, %r11d
	sha256rnds2 %xmm4, %xmm5
	sub %eax, %r13d
	sha1msg1 %xmm6, %xmm1
	rol %eax, 6
	add %eax, %ebx
	pxor %xmm6, %xmm8
	add %r12d, [data + %r10*4 + 44]
	add %r12d, -1120210380
	sha1msg2 %xmm6, %xmm10
	andn %r13d, %eax, %r11d
	sha1nexte %xmm13, %xmm6
	xor %r13d, %ebx
	sub %r12d, %r13d
	movdqa %xmm1, %xmm15
	rol %r12d, 10
	add %r12d, %eax
	sha1rnds4 %xmm1, %xmm13, 3
	add %r11d, [data + %r10*4 + 8]
	add %r11d, 718787258
	movdqu %xmm2, [chain + 16]
	andn %r13d, %r12d, %ebx
	paddd %xmm1, %xmm2
	xor %r13d, %eax
	sub %r11d, %r13d
	movdqu %xmm2, [chain + 32]
	rol %r11d, 15
	add %r11d, %r12d
	sha1nexte %xmm15, %xmm2
	add %ebx, [data + %r10*4 + 36]
	add %ebx, -343485552
	movdqu %xmm2, [chain + 48]
	andn %r13d, %r11d, %eax
	paddd %xmm4, %xmm2
	xor %r13d, %r12d
	sub %ebx, %r13d
	movdqu %xmm2, [chain + 64]
	rol %ebx, 21
	add %ebx, %r11d
	paddd %xmm5, %xmm2
	add %eax, [chain + 0]
	mov [chain + 0], %eax
	add %ebx, [chain + 4]
	mov [chain + 4], %ebx
	add %r11d, [chain + 8]
	mov [chain + 8], %r11d
	add %r12d, [chain + 12]
	mov [chain + 12], %r12d
	movdqu [chain + 80], %xmm12
	movdqu [chain + 16], %xmm1
	movdqu [chain + 32], %xmm15
	movdqu [chain + 48], %xmm4
	movdqu [chain + 64], %xmm5
	movdqa %xmm2, %xmm1
	movdqa %xmm3, %xmm15
	movdqa %xmm1, %xmm14
	add %r10d, 16
	cmp %r10d, words
	jb .loop
.done:
	nop
}

@(private, rodata)
KAMBR_SWAP := #simd[16]u8{3,2,1,0,7,6,5,4,11,10,9,8,15,14,13,12}

@(private)
kambr_reduce_crc :: asm(
	chain: ^[24]u32, constants: ^[8]u32,
) [#volatile, #clobber memory] {
	movdqu %xmm1, [chain + 80]
	movdqa %xmm2, %xmm1
	pxor %xmm2, %xmm1
	movdqu %xmm3, [constants + 0]
	movdqu %xmm4, [constants + 16]
	palignr %xmm2, %xmm1, 8
	pclmulqdq %xmm1, %xmm3, 16
	pxor %xmm1, %xmm2
	movdqa %xmm2, %xmm1
	pclmulqdq %xmm2, %xmm4, 0
	pclmulqdq %xmm2, %xmm4, 16
	pxor %xmm1, %xmm2
	movdqu [chain + 80], %xmm1
}
