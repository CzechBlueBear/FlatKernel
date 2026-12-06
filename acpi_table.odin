package efi_boot

// pointer to the XSDT table
ACPI_XSDP :: struct {
	signature: [8]u8,
	checksum:  u8,
	oem_id:    [6]u8,
	revision:  u8,
	rsdt_address:	u32,	// deprecated since version 2.0
	length:		u32,
	xsdt_address:	uintptr,
	extended_checksum: u8,
	reserved:	[3]u8
}

/*
 Universal header present at the start of every ACPI table.
 */
ACPI_Table_Header :: struct {
	/*
	 Name of the table, e.g. "XSDT" or "APEI".
	 */
	signature:	[4]u8,
	/*
	 Length of the entire table, in bytes.
	 */
	length:		u32,
	revision:	u8,
	checksum:	u8,
	oem_id:		[6]u8,
	oem_table_id: [8]u8,
	oem_revision:	u32,
	creator_id:	u32,
	creator_revision: u32
}

MAX_XSDT_ENTRIES :: 64

ACPI_XSDT :: struct {
	hdr:		ACPI_Table_Header,
}

/*
 Computes the number of child tables referenced by the XSDT table,
 using the table size (from its header) and the size of the header itself.
 */
xsdt_get_entry_count :: proc (table: ^ACPI_XSDT) -> u32 {
	xsdt_byte_size := table.hdr.length
	extra_bytes := xsdt_byte_size - size_of(ACPI_Table_Header)
	entry_count := extra_bytes/8
	return entry_count
}

/*
 Returns a pointer to the child ACPI table referenced by the XSDT table.
 */
xsdt_get_entry :: proc (table: ^ACPI_XSDT, entry_index: u32) -> ^ACPI_Table_Header {

	// calculate the offset of the desired entry from the start of the table
	entry_offset := uintptr(size_of(ACPI_Table_Header)) + uintptr(entry_index*8)

	entry := cast(^uintptr)(uintptr(table) + entry_offset)
	return cast(^ACPI_Table_Header)(entry^)
}
