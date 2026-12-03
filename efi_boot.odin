package efi_boot

// symbol that indicates that floating point math is in use (Odin always uses SSE so this is always true)
@(export, link_name="_fltused")
_fltused: i32 = 1

Handle :: distinct rawptr
Status :: distinct u64

Simple_Text_Output_Protocol :: struct {
	Reset: proc () -> rawptr,
	OutputString: proc (this: ^Simple_Text_Output_Protocol, str: cstring16),
}

System_Table :: struct {
	Header: [24]u8,			// EFI_TABLE_HEADER
	FirmwareVendor: ^u16,
	FirmwareRevision: u32,
	ConsoleInHandle: Handle,
	ConIn: rawptr,
	ConsoleOutHandle: Handle,
	ConOut: ^Simple_Text_Output_Protocol
}

/*
 Executes the HLT instruction (pauses the processor until an interrupt comes).
 */
do_hlt :: asm () -> ! {
	hlt
}

/*
 Halts the machine and waits for reboot.
 */
halt_cpu :: proc () -> ! {
	for {
		do_hlt()
	}
}

@export efi_main :: proc (image_handle: Handle, system_table: ^System_Table) {
    system_table.ConOut->OutputString(
        "Hello from UEFI!\r\n"
    )

    halt_cpu()
}
