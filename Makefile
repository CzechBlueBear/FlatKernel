build:
	nasm -f elf32 kernel.asm -o kernasm.o
	gcc -m32 -c kernel_main.c -o kernel_main.o
	ld -m elf_i386 -T kernel_link.ld -o kernel kernasm.o kernel_main.o

test:
	qemu-system-i386 -kernel ./kernel

