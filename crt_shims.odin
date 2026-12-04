package efi_boot

import "base:intrinsics"

@private asm_memset :: asm (dst: rawptr, byte_value: u8, count: uint) [
	dst = %rdi,
	byte_value = %al,
	count = %rcx,
	#clobber %flags,
	#clobber memory,
] {
	cld
	rep
	stosb
}

@(export, link_name="memset")
memset :: proc "c" (dst: rawptr, val: i32, count: uint) -> rawptr {
	if count > 0 {
		asm_memset(dst, u8(val), count)
	}
	return dst
}

@private asm_memcpy :: asm (dst, src: rawptr, count: uint) [
	dst = %rdi,
	src = %rsi,
	count = %rcx,
	#clobber %flags,
	#clobber memory,
] {
	cld
	rep
	movsb
}

@(export, link_name="memcpy")
memcpy :: proc "c" (dst, src: rawptr, count: uint) -> rawptr {
	if count > 0 {
		asm_memcpy(dst, src, count)
	}
	return dst
}

// @(export, link_name="memcpy")
// memcpy :: proc "c" (dst, src: rawptr, count: uint) -> rawptr {
//     if count > 0 {
//         intrinsics.asm(
//             "rep movsb",
//             "{rdi},{rsi},{rcx},~{rdi},~{rsi},~{rcx},~{memory}",
//             dst, src, count,
//         )
//     }
//     return dst
// }


// @(export, link_name="memmove")
// memmove :: proc "c" (dst, src: rawptr, count: uint) -> rawptr {
//     if count == 0 || dst == src {
//         return dst
//     }
//     d := uintptr(dst)
//     s := uintptr(src)
//     if d < s || d >= s + uintptr(count) {
//         intrinsics.asm(
//             "rep movsb",
//             "{rdi},{rsi},{rcx},~{rdi},~{rsi},~{rcx},~{memory}",
//             dst, src, count,
//         )
//     } else {
//         // Copy backwards for overlapping regions
//         intrinsics.asm(
//             "std; rep movsb; cld",
//             "{rdi},{rsi},{rcx},~{rdi},~{rsi},~{rcx},~{memory}",
//             rawptr(d + uintptr(count) - 1),
//             rawptr(s + uintptr(count) - 1),
//             count,
//         )
//     }
//     return dst
// }
