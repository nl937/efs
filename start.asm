; EFS - Extendible Forth System
; 16-bit x86 entry code

; Define 16-bit real-mode code
[bits 16]
; Load at BIOS start address
[org 0x7C00]

; Entry point
jmp _start

print_line:
    ; Prints message from starting address in DS:SI
    mov ah, 0x0E
    loop:
        lodsb
        cmp al, 0
        je done
        int 0x10
        jmp loop
    done:
        ; Print new-line
        mov al, 0x0D
        int 0x10
        mov al, 0x0A
        int 0x10
        ret

dsk_read_err:
    mov SI, ERR_MSG
    call print_line
    hlt_loop:
        jmp hlt_loop

_start:
    xor AX, AX
    mov DS, AX
    mov ES, AX
    mov SS, AX
    mov SP, 0x7C00
    ; Print message
    mov SI, START_MSG
    call print_line
    ; Load next sector
    mov AH, 0x02 ; Function number
    mov AL, 0x02 ; Read two sectors
    mov CH, 0x00 ; Cylinder
    mov CL, 0x02 ; Sector
    mov DH, 0x00 ; Head
    mov BX, 0x7E00 ; Address pointer
    int 0x13
    jc dsk_read_err
    mov SI, READ_MSG
    call print_line
    ; Enable cursor blink
    mov AX, 0x1003
    mov BX, 0x0001
    int 0x10
    ; Disable interrupts
    cli
    ; Enable A20 line
    in AL, 0x92
    or AL, 2
    out 0x92, AL
    ; Load GDT register
    lgdt [GDTR]
    ; Set protected mode
    mov EAX, CR0
    or EAX, 1
    mov CR0, EAX
    ; Jump to protected mode code
    jmp 0x08:s2

; Start message
START_MSG: db 'EFS - Extendible Forth System', 0
READ_MSG: db 'Read bootloader', 0
ERR_MSG: db 'Disk read failed!', 0

; GDT
GDT_begin:
    ; Null segment
    dq 0x00000000
    ; Code segment
    dw 0xFFFF ; Lower limit word
    dw 0x0000 ; Lower base word
    db 0x00 ; Upper base byte
    db 0b10011010 ; Access byte
    db 0b11001111 ; flags + upper limit nibble
    db 0x00 ; Highest base byte
    ; Data segment
    dw 0xFFFF ; Lower limit word
    dw 0x0000 ; Lower base word
    db 0x00 ; Upper base byte
    db 0b10010010 ; Access byte
    db 0b11001111 ; flags + upper limit nibble
    db 0x00 ; Highest base byte
GDT_end:

; GDTR
GDTR:
    ; GDT size
    dw (GDT_end - GDT_begin) - 1
    ; GDT offset
    dd GDT_begin

; End of first sector
times 510-($-$$) db 0
dw 0xAA55

; Protected mode code
s2:
    incbin "main.bin"