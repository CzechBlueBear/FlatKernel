bits 32  ;nasm directive - 32 bit

        section .text
         ;multiboot spec
         align 4
         dd 0x1BADB002           ; older magic - v1
	 ;dd 0xe85250d6            ; magic - v2
         dd 0x00                  ; flags
         dd - (0x1BADB002 + 0x00) ; checksum
         
        global start              ; to set symbols from source code as global 
        extern kernel_main        ; kernel_main is the function in C file

        start:
         cli                      ; clear interrupts-- to diable interrupts
         mov esp, stack_space     ; set stack pointer
	 push eax                 ; simulate an initial frame
	 push ebx
         call kernel_main         ; calls the main kernel function from c file
	
	_stop:                    ; barrier - we should not get here except for late shutdown phase
	 cli
         hlt                      ; halt the CPU
	 jmp _stop
         
        section .bss
        resb 8192 ;8KB memory reserved for the stack

	stack_space:  
