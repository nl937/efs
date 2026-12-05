; EFS - Extendible Forth System
; 32-bit primary Forth interpreter

; Protected mode 32-bit code
[bits 32]
[org 0x7E00]

s2:
    ; Update data selector offset
    mov AX, 0x10
    mov DS, AX
    mov SS, AX
    mov ES, AX
    mov FS, AX
    mov GS, AX
    ; Set stack pointer
    mov ESP, 0x7E00

    xor EAX, EAX
    call VGA_CLEAR
    call VGA_ENABLE_BLINK
    mov EAX, START_MSG
    call TTY_PRINT_LINE
    jmp forth

forth:
    mov EAX, "> "
    call TTY_PRINT_CHAR
    .loop:
        call TTY_GET_KEY
        ; Test for enter
        cmp EAX, 0x0D
        je .new_statement
        call TTY_PRINT_CHAR
        jmp .loop
        .new_statement:
            call TTY_NEW_LINE
            mov EAX, "> "
            call TTY_PRINT_CHAR
            jmp .loop

START_MSG: db 'EFS - Extendible Forth System', 10, 0

%include "tty.asm"