#!/usr/bin/env bash
# Regenerate the two run kernels. Odin owns the calling convention,
# including the nonvolatile vector registers on Windows.
set -euo pipefail
cd "$(dirname "$0")"
kambr="$(realpath "${1:-../kambr}")"
source_file="$kambr/demo/haeshr/haeshr.kambr"
tmp="$(mktemp -d)"
trap 'rm -rf "${tmp:?}"' EXIT
compiler="${KAMBRC:-$kambr/_build/default/src/bin/main.exe}"
"$compiler" --target x86-sse2 --x86-features sha,ssse3,pclmul,bmi1 \
    --schedule balanced --emit-c "$source_file" -o "$tmp/haeshr.c"
# Expand the assembler strings in the native backend's C output.
gcc -S -std=gnu11 "$tmp/haeshr.c" -o "$tmp/haeshr.s"

awk '
BEGIN {
    print "// Generated from Kambr demo/haeshr/haeshr.kambr by generate.sh."
    print "package haeshr"
}
FNR == NR {
    if (/^const (rounds|reduction):/) {
        array = 1
        sub(/:/, "", $2)
        print "\n@(private, rodata)"
        print "KAMBR_" toupper($2) " := " $3 "{"
    } else if (array && /^\]/) {
        print "}"
        array = 0
    } else if (array) {
        sub(/^  /, "\t")
        if (!/,$/) $0 = $0 ","
        print
    }
    next
}
/^compress:$/ {
    kind = 1
    print "\n@(private)"
    print "kambr_compress :: asm("
    print "\tdata: [^]u8, words: i32, chain: ^[24]u32,"
    print "\tconstants: ^[68]u32, swap: ^#simd[16]u8,"
    print ") [#volatile, #clobber memory] {"
    next
}
/^reduce_crc:$/ {
    kind = 2
    print "\n@(private)"
    print "kambr_reduce_crc :: asm("
    print "\tchain: ^[24]u32, constants: ^[8]u32,"
    print ") [#volatile, #clobber memory] {"
    next
}
/^\.Lkambr_view_compress_swap:$/ {
    getline
    if ($1 != ".byte") exit 1
    print "\n@(private, rodata)"
    print "KAMBR_SWAP := #simd[16]u8{" $2 "}"
    swap++
}
kind && $1 == "ret" {
    print "}"
    done++
    kind = 0
}
!kind || $1 ~ /^(push|pop|\.p2align)$/ { next }
# Odin checks the two fixed view lengths. The variable view is
# passed only for nonempty runs of complete 64-byte blocks.
$1 == "cmp" && $2 != "r10d," {
    limit = (kind == 1 || $2 == "esi,") ? 24 : 8
    if ($3 > limit || getline <= 0 || !/jb .*_trap/) exit 1
    next
}
/^\.Lkambr_view_compress_finish/ { print ".done:\n\tnop"; next }
/^\.Lkambr_view_compress_loop/ { print ".loop:"; next }
{
    sub(/^ +/, "\t")
    sub(/(DWORD|XMMWORD) PTR /, "")
    sub(/rip \+ \.Lkambr_view_compress_swap/, "swap")
    sub(/\.Lkambr_view_compress_loop[0-9]+/, ".loop")
    sub(/\.Lkambr_view_compress_finish[0-9]+/, ".done")
    gsub(/\<rdi\>/, kind == 1 ? "data" : "chain")
    gsub(/\<rdx\>/, kind == 1 ? "chain" : "constants")
    gsub(/\<r8\>/, "constants")
    gsub(/\<esi\>/, "words")
    # Reserve the frame pointer for the enclosing procedure.
    gsub(/\<ebp\>/, "r11d")
    gsub(/\<(eax|ebx|r1[01234]d?|xmm[0-9]+)\>/, "%&")
    print
}
END { if (done != 2 || swap != 1) exit 1 }
' "$source_file" "$tmp/haeshr.s" > "$tmp/kambr.odin"
mv "$tmp/kambr.odin" kambr_amd64.odin
