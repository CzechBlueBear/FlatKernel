bits 32  ;nasm directive - 32 bit

global start              ; to set symbols from source code as global
extern kernel_main        ; kernel_main is the function in C file

section .text
        ;multiboot spec
        align 4
        dd 0x1BADB002           ; older magic - v1
        ;dd 0xe85250d6            ; magic - v2
        dd 0x00                  ; flags
        dd - (0x1BADB002 + 0x00) ; checksum

        start:
                cli                      ; clear interrupts-- to diable interrupts
                mov esp, stack_space     ; set stack pointer
                push eax                 ; simulate an initial frame
                push ebx
                call kernel_main         ; calls the main kernel function from c file

        ; halts the machine in case we exit from the kernel
        _stop:
               cli
               hlt                     ; halt the CPU
               jmp _stop               ; loop endlessly if interrupted

section .bss
        resb 2*1024*1024               ; 2 MB memory reserved for the kernel stack

        stack_space:
