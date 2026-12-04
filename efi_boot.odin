package efi_boot

// check if we agree with environment about sizes of basic stuff
//assert(size_of(rawptr) == size_of(u64))

// symbol that indicates that floating point math is in use (Odin always uses SSE so this is always true)
@(export, link_name="_fltused")
_fltused: i32 = 1

Handle :: distinct rawptr
Status :: distinct u64

//foreign ExitBootServices: proc (image_handle: Handle, map_key: uint) -> Status ---

Simple_Text_Output_Protocol :: struct {
	Reset: proc () -> rawptr,
	OutputString: proc (this: ^Simple_Text_Output_Protocol, str: cstring16),
}

SYSTEM_TABLE_SIGNATURE :: 0x5453595320494249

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
	BootServices:            ^Boot_Services,
	NumberOfTableEntries:    uint,
	ConfigurationTable:      rawptr,
}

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

Boot_Services :: struct {
	Hdr: Table_Header,
	RaiseTPL: proc (new_tpl: TPL) -> TPL,
	RestoreTPL: proc (old_tpl: TPL),
	AllocatePages: proc (ty: Allocate_Type, mt: Memory_Type, count: uint, memory: ^rawptr) -> Status,

    // EFI_ALLOCATE_PAGES              AllocatePages;
    // EFI_FREE_PAGES                  FreePages;
    // EFI_GET_MEMORY_MAP              GetMemoryMap;
    // EFI_ALLOCATE_POOL               AllocatePool;
    // EFI_FREE_POOL                   FreePool;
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

ST: ^System_Table
BS: ^Boot_Services

println :: proc (text: []cstring16) {
	for t in text {
		ST.ConOut->OutputString(t)
	}
	ST.ConOut->OutputString("\r\n")
}

@export efi_main :: proc (image_handle: Handle, system_table: ^System_Table) {
    ST = system_table
    BS = system_table.Boot_Services

    println({"FlatKernel 0.0.1: booting from EFI."})
    println({"efi: FirmwareVendor: ", cstring16(ST.FirmwareVendor)})

    halt_cpu()
}
