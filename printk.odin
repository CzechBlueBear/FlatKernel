package efi_boot

import "core:fmt"
import "core:unicode/utf16"

// static buffers for use when we do not yet have usable heap
PRINTK_BUFFER_SIZE :: 256
printk_buffer: [PRINTK_BUFFER_SIZE]u8
printk_u16_buffer: [PRINTK_BUFFER_SIZE]u16

printk :: proc (format: string, args: ..any) {
	text := fmt.bprintf(printk_buffer[:], format, ..args)

	// Odin uses UTF-8 for its strings so we must convert
	l := utf16.encode_string(printk_u16_buffer[:], text)

	// place the terminating NUL character, making it C-safe
	if l < PRINTK_BUFFER_SIZE {
		printk_u16_buffer[l] = u16(0)
	} else {
		// ...even if we had to shorten the printed string by one
		printk_u16_buffer[PRINTK_BUFFER_SIZE-1] = u16(0)
	}
	output := cast(cstring16)(&printk_u16_buffer[0])

	// print it using EFI boot console
	ST.ConOut->OutputString(output)
	ST.ConOut->OutputString("\r\n")
}
