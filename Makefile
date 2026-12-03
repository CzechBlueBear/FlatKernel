EXE=build/esp/EFI/BOOT/BOOTX64.EFI

all: ${EXE}

build/efi_boot.o: efi_boot.c
	clang -target x86_64-unknown-windows \
		-ffreestanding \
		-fno-stack-protector \
		-mno-stack-arg-probe \
		-fshort-wchar \
		-mno-red-zone \
		-c efi_boot.c -o build/efi_boot.o

${EXE}: build/efi_boot.o
	lld-link -subsystem:efi_application \
		-nodefaultlib \
		-dll \
		-entry:efi_main \
		build/efi_boot.o -out:build/esp/EFI/BOOT/BOOTX64.EFI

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
