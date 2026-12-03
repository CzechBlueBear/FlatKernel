package efi_boot

EFI_HANDLE :: distinct rawptr
EFI_STATUS :: distinct u64

SimpleTextOutputProtocol :: struct {
	Reset: proc () -> rawptr,
	OutputString: proc (this: ^SimpleTextOutputProtocol, str: cstring16),
}

EFI_SYSTEM_TABLE :: struct {
	Header: [24]u8,			// EFI_TABLE_HEADER
	FirmwareVendor: ^u16,
	FirmwareRevision: u32,
	ConsoleInHandle: EFI_HANDLE,
	ConIn: rawptr,
	ConsoleOutHandle: EFI_HANDLE,
	ConOut: ^SimpleTextOutputProtocol
}

do_hlt :: asm () -> ! {
	hlt
}

halt_cpu :: proc () {
	for {
		do_hlt()
	}
}

@export efi_main :: proc (ImageHandle: EFI_HANDLE, SystemTable: EFI_SYSTEM_TABLE) {
    SystemTable.ConOut->OutputString(
        "Hello from UEFI!\r\n"
    )

    halt_cpu()
}

@(export, link_name="_fltused")
_fltused: i32 = 1
