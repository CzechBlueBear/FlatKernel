EXE=build/esp/EFI/BOOT/BOOTX64.EFI

all: ${EXE}

clean:
	@rm *.o
	@rm *.obj
	@rm build/*.o
	@rm build/*.obj

SOURCES=efi_boot.odin crt_shims.odin printk.odin acpi_table.odin

build/efi_boot.o: efi_boot.c
	clang -target x86_64-unknown-windows \
		-ffreestanding \
		-fno-stack-protector \
		-mno-stack-arg-probe \
		-fshort-wchar \
		-mno-red-zone \
		-c efi_boot.c -o build/efi_boot.o

build/FlatKernel.obj: ${SOURCES}
	odin build . \
		-target:freestanding_amd64_win64 \
		-build-mode:obj \
		-disable-red-zone \
		-use-single-module
	mv *.obj build/

${EXE}: build/FlatKernel.obj
	lld-link -subsystem:efi_application \
		-nodefaultlib \
		-dll \
		-entry:efi_main \
		build/*.obj -out:build/esp/EFI/BOOT/BOOTX64.EFI

efi_test:
	qemu-system-x86_64 \
		-drive if=pflash,format=raw,readonly=on,file=OVMF_CODE.fd \
		-drive format=raw,file=fat:rw:build/esp \
		-net none

#build:
#	#nasm -f elf64 bootstrap.asm -o bootstrap.o
#	nasm -f elf64 kernel.asm -o kernasm.o
#	gcc -m64 -c kernel_main.c -o kernel_main.o
#	ld -m elf_x86_64 -o kernel kernasm.o kernel_main.o     # -T kernel_link.ld 
#
#test:
#	qemu-system-x86_64 -kernel ./kernel
