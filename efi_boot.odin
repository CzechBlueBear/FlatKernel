package efi_boot

import "core:fmt"
import "core:unicode/utf16"

// symbol that indicates that floating point math is in use (Odin always uses SSE so this is always true)
@(export, link_name="_fltused")
_fltused: i32 = 1

Handle :: distinct rawptr

// this is in fact an UUID; normally we would use core:encoding.uuid
// but that would not compile in freestanding mode
GUID :: struct {
	data1: u32,
	data2: u16,
	data3: u16,
	data4: [8]u8
}

ACPI_20_TABLE_GUID :: GUID { 0x8868e871, 0xe4f1, 0x11d3, {0xbc, 0x22, 0x0, 0x80, 0xc7, 0x3c, 0x88, 0x81} }

Status :: enum u64 {
	Success = 0,
	Load_Error = 1,
	Invalid_Parameter = 2,
	Unsupported = 3,
	Bad_Buffer_Size = 4,
	Buffer_Too_Small = 5,
	Not_Ready = 6,
	Device_Error = 7,
	Write_Protected = 8,
	Out_Of_Resources = 9,
	Volume_Corrupted = 10,
	Volume_Full = 11,
	No_Media = 12,
	Media_Changed = 13,
	Not_Found = 14,
	Access_Denied = 15,
	No_Response = 16,
	No_Mapping = 17,
	Timeout = 18,
	Not_Started = 19,
	Already_Started = 20,
	Aborted = 21,
	ICMP_Error = 22,
	TFTP_Error = 23,
	Protocol_Error = 24,
	Incompatible_Version = 25,
	Security_Violation = 26,
	CRC_Error = 27,
	End_Of_Media = 28,
	End_Of_File = 31,	// !
	Invalid_Language = 32,
	Compromised_Data = 33,
	IP_Address_Conflict = 34,
	HTTP_Error = 35,
}

//foreign ExitBootServices: proc (image_handle: Handle, map_key: uint) -> Status ---

Simple_Text_Output_Protocol :: struct {
	Reset: proc () -> rawptr,
	OutputString: proc (this: ^Simple_Text_Output_Protocol, str: cstring16),
}

SYSTEM_TABLE_SIGNATURE :: 0x5453595320494249

/*
 Header at the start of every UEFI table.
 May contain additional fields. Always check the header size.
 */
Table_Header :: struct {
	Signature: u64,			// SYSTEM_TABLE_SIGNATURE
	Revision: u32,
	HeaderSize: u32,
	CRC32: u32,
	Reserved: u32
}

/*
 Passed by the UEFI firmware to efi_main() as a pointer.
 May contain additional fields. Check the header size first.
 */
System_Table :: struct {
	Hdr:                     Table_Header,
	FirmwareVendor:          ^u16,
	FirmwareRevision:        u32,
	ConsoleInHandle:         Handle,
	ConIn:                   rawptr,
	ConsoleOutHandle:        Handle,
	ConOut:                  ^Simple_Text_Output_Protocol,
	StandardErrorHandle:     Handle,
	StdErr:                  ^Simple_Text_Output_Protocol,
	RuntimeServices:         rawptr,
	boot_services:           ^Boot_Services,
	number_of_table_entries: uint,
	configuration_tables:    [^]Configuration_Table,
}

Configuration_Table :: struct {
	vendor_guid: 		GUID,
	vendor_table: 		rawptr,
}

/*
 Task priorities.
 */
TPL :: enum {
	Application = 4,
	Callback = 8,
	Notify = 16,
	High_Level = 32
}

Allocate_Type :: enum {
	Allocate_Any_Pages,
    Allocate_Max_Address,
    Allocate_Address,
}

Memory_Type :: enum {
    Reserved_Memory_Type,
    Loader_Code,
    Loader_Data,
    Boot_Services_Code,
    Boot_Services_Data,
    Runtime_Services_Code,
    Runtime_Services_Data,
    Conventional_Memory,
    Unusable_Memory,
    ACPI_Reclaim_Memory,
    ACPI_Memory_NVS,
    Memory_Mapped_IO,
    Memory_Mapped_IO_Port_Space,
    Pal_Code,
    Persistent_Memory,
    Unaccepted_Memory_Type,
}

/*
 Describes a memory region, as returned by GetMemoryMap().
 The size of this structure can change; always use the size returned by GetMemoryMap().
 */
Memory_Descriptor :: struct {
	type: 				Memory_Type,
	_: 					u32,
	physical_start: 	u64,
	virtual_start: 		u64,
	number_of_pages: 	u64,
	attribute: 			u64,
}

Boot_Services :: struct {
	hdr: Table_Header,
	raise_tpl:      proc (new_tpl: TPL) -> TPL,
	restore_tpl:    proc (old_tpl: TPL),
	allocate_pages: proc (ty: Allocate_Type, mt: Memory_Type, page_count: uint, memory: ^rawptr) -> Status,
	free_pages:     proc (memory: rawptr, page_count: uint) -> Status,
	get_memory_map: proc (map_buffer_byte_size: ^u32, map_buffer: ^Memory_Descriptor, key: ^u32, descriptor_size: ^u32, descriptor_version: ^u32) -> Status,
	allocate_pool:  proc (type: Memory_Type, size: u32, memory: ^rawptr) -> Status,
	free_pool:      proc (memory: rawptr) -> Status,

    // EFI_CREATE_EVENT                CreateEvent;
    // EFI_SET_TIMER                   SetTimer;
    // EFI_WAIT_FOR_EVENT              WaitForEvent;
    // EFI_SIGNAL_EVENT                SignalEvent;
    // EFI_CLOSE_EVENT                 CloseEvent;
    // EFI_CHECK_EVENT                 CheckEvent;
    // EFI_INSTALL_PROTOCOL_INTERFACE  InstallProtocolInterface;
    // EFI_REINSTALL_PROTOCOL_INTERFACE ReinstallProtocolInterface;
    // EFI_UNINSTALL_PROTOCOL_INTERFACE UninstallProtocolInterface;
    // EFI_HANDLE_PROTOCOL             HandleProtocol;
    // EFI_HANDLE_PROTOCOL             PCHandleProtocol;
    // EFI_REGISTER_PROTOCOL_NOTIFY    RegisterProtocolNotify;
    // EFI_LOCATE_HANDLE               LocateHandle;
    // EFI_LOCATE_DEVICE_PATH          LocateDevicePath;
    // EFI_INSTALL_CONFIGURATION_TABLE InstallConfigurationTable;
    // EFI_IMAGE_LOAD                  LoadImage;
    // EFI_IMAGE_START                 StartImage;
    // EFI_EXIT                        Exit;
    // EFI_IMAGE_UNLOAD                UnloadImage;
    // EFI_EXIT_BOOT_SERVICES          ExitBootServices;
    // EFI_GET_NEXT_MONOTONIC_COUNT    GetNextMonotonicCount;
    // EFI_STALL                       Stall;
    // EFI_SET_WATCHDOG_TIMER          SetWatchdogTimer;
    // EFI_CONNECT_CONTROLLER          ConnectController;
    // EFI_DISCONNECT_CONTROLLER       DisconnectController;
    // EFI_OPEN_PROTOCOL               OpenProtocol;
    // EFI_CLOSE_PROTOCOL              CloseProtocol;
    // EFI_OPEN_PROTOCOL_INFORMATION   OpenProtocolInformation;
    // EFI_PROTOCOLS_PER_HANDLE        ProtocolsPerHandle;
    // EFI_LOCATE_HANDLE_BUFFER        LocateHandleBuffer;
    // EFI_LOCATE_PROTOCOL             LocateProtocol;
    // EFI_INSTALL_MULTIPLE_PROTOCOL_INTERFACES InstallMultipleProtocolInterfaces;
    // EFI_UNINSTALL_MULTIPLE_PROTOCOL_INTERFACES UninstallMultipleProtocolInterfaces;
    // EFI_CALCULATE_CRC32             CalculateCrc32;
    // EFI_COPY_MEM                    CopyMem;
    // EFI_SET_MEM                     SetMem;
    // EFI_CREATE_EVENT_EX             CreateEventEx;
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

// the basic system information structures passed to us by EFI
ST: ^System_Table
BS: ^Boot_Services
RSDP: rawptr

// buffers to use as scratchpads before we establish allocable memory
MEMORY_MAP_BUFFER_SIZE :: 16384
memory_map_buffer: [MEMORY_MAP_BUFFER_SIZE]u8
PRINTF_BUFFER_SIZE :: 256
printf_buffer: [PRINTF_BUFFER_SIZE]u8
printf_u16_buffer: [PRINTF_BUFFER_SIZE]u16

println :: proc (text: []cstring16) {
	for t in text {
		ST.ConOut->OutputString(t)
	}
	ST.ConOut->OutputString("\r\n")
}

println_string :: proc (text: string) {
	string_to_cstring16(printf_u16_buffer[:], text)
	println({ cast(cstring16)(&printf_u16_buffer[0]) })
}

string_to_cstring16 :: proc (buf: []u16, original: string) -> int {
	l := min(len(buf), 1 + len(original))
	i: int
	for i in 0..<l {
		buf[i] = u16(original[i])
	}
	buf[i] = 0
	return i
}

/*
 Used when an error is detected so serious that we don't know how to continue.
 Prints the message to the console and halts the whole machine.
 */
panic :: proc (message: cstring16) -> ! {
	println({ message })
	halt_cpu()
}

@export efi_main :: proc (image_handle: Handle, system_table: ^System_Table) {
	ST = system_table
	BS = system_table.boot_services

	// print the first message as soon as we can - confirm we are live
	printk("efi_boot: Starting from EFI firmware.")

	printk("efi_boot: FirmwareVendor: %v", cstring16(ST.FirmwareVendor))

	// load memory map, and print the most interesting parts
	// so the operator can check manually if it makes sense
	memory_map_size: u32 = MEMORY_MAP_BUFFER_SIZE
	memory_map_key: u32
	descriptor_size: u32
	descriptor_version: u32
	result := BS.get_memory_map(&memory_map_size, cast([^]Memory_Descriptor)&memory_map_buffer, &memory_map_key, &descriptor_size, &descriptor_version)
	if result != .Success {
		panic("efi_boot: get_memory_map() failed, cannot continue!")
	}
	else {
		printk("efi_boot: EFI memory map obtained:")
	}

	memory_descriptors := cast([^]Memory_Descriptor)(&memory_map_buffer)
	descriptor_count := memory_map_size/descriptor_size

	for i in 0..<descriptor_count {
		desc := memory_descriptors[i]
		if desc.type == Memory_Type.Boot_Services_Code || desc.type == Memory_Type.Boot_Services_Data {
			continue
		}
		printk("efi_boot:    #%d type %v: start real %v virt %v, size 0x%x",
			i, desc.type, desc.physical_start, desc.virtual_start, desc.number_of_pages)
	}

	// find the ACPI Root System Description Pointer in the EFI tables
	printk("efi_boot: scanning %d EFI config tables...", ST.number_of_table_entries)
	for i in 0..<ST.number_of_table_entries {
		config_table := ST.configuration_tables[i]

		if config_table.vendor_guid == ACPI_20_TABLE_GUID {
			RSDP = config_table.vendor_table
			println({ "efi_boot: found the RSDP table"})
			break
		}
	}
	if RSDP == nil {
		panic("efi_boot: could not find the ACPI RSDP table, cannot continue!")
	}

	// leave EFI environment, now it's only the hardware and us
	//BS.exit_boot_services()

	// TODO: enter kernel main loop

	// we should not normally reach this but ensure that the machine halts properly if we do
	halt_cpu()
}
