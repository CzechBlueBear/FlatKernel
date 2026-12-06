package efi_boot

// pointer to the XSDT table
ACPI_XSDP :: struct {
	signature: [8]u8,
	checksum:  u8,
	oem_id:    [6]u8,
	revision:  u8,
	rsdt_address:	u32,	// deprecated since version 2.0
	length:		u32,
	xsdt_address:	u64,
	extended_checksum: u8,
	reserved:	[3]u8
}

ACPI_SDT_Header :: struct {
	signature:	[4]u8,
	length:		u32,
	revision:	u8,
	checksum:	u8,
	oem_id:		[6]u8,
	oem_table_id: [8]u8,
	oem_revision:	u32,
	creator_id:	u32,
	creator_revision: u32
}
