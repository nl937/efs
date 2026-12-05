; EFS - Extendible Forth System
; Primary TTY output functions

[bits 32]

; VGA variables
VGA_ADDR: dd 0xB8000
VGA_SECOND_LINE: dd 0xB80A0
VGA_LAST_LINE: dd 0xB8F00
VGA_HRES: db 160 ; Resolution in bytes
VGA_HRES_DW: db 40 ; Resolution in dwords
VGA_VRES: db 25
VGA_SIZE: dw 4000 ; Total resolution in bytes
VGA_SIZE_DW: dw 1000
VGA_SCROLL_SIZE: dw 960 ; Total resolution in dwords of screen minus one line
VGA_ATTRIB: db 0x0F
VGA_CURS_X: db 0
VGA_CURS_Y: db 0
VGA_LAST_ADDR: dd 0

; TTY variables
TTY_SHIFT_ON: db 0

VGA_ENABLE_BLINK:
    push EDX
    push EAX
    ; 1. Reset 0x3C0 flip-flop to "index" state by reading Input Status 1 (0x3DA)
    mov dx, 0x03DA
    in al, dx

    ; 2. Select Mode Control register (0x10) + set bit 5 (0x20) to keep video enabled
    mov dx, 0x03C0
    mov al, 0x10 | 0x20
    out dx, al

    ; 3. Read current value from 0x3C1, set bit 3 (blink enable), write back to 0x3C0
    mov dx, 0x03C1
    in al, dx
    or al, 0x08
    mov dx, 0x03C0
    out dx, al
    pop EAX
    pop EBX
    ret

; Clear VGA screen
VGA_CLEAR:
    push EAX
    push ECX
    push ESI
    push EDI
    ; Clear direction flag
    cld
    ; Load dest addr
    mov EDI, [VGA_ADDR]
    ; Load size
    mov ECX, VGA_SIZE_DW
    mov EAX, 0x00
    rep stosd
    pop EDI
    pop ESI
    pop ECX
    pop EAX
    ret

VGA_SCROLL_ONE_LINE:
    push ECX
    push ESI
    push EDI
    ; Clear direction flag
    cld
    ; Load source addr
    mov ESI, [VGA_SECOND_LINE]
    ; Load dest addr
    mov EDI, [VGA_ADDR]
    movzx ECX, word [VGA_SCROLL_SIZE]
    rep movsd
    
    ; Clear last line
    ; Load dest addr
    mov EDI, [VGA_LAST_LINE]
    ; Load size
    movzx ECX, byte [VGA_HRES_DW]
    mov EAX, 0x0F000F00
    rep stosd

    pop EDI
    pop ESI
    pop ECX
    ret

TTY_TEST_SCREEN_OVERFLOW:
    ; Test to see if we are overflowing the screen
    mov BL, [VGA_CURS_Y]
    cmp BL, [VGA_VRES]
    jb .next
    mov byte [VGA_CURS_Y], 24
    call VGA_SCROLL_ONE_LINE
    .next:
    ret

; Print VGA character (data in EAX)
TTY_PRINT_CHAR:
    push EDX
    push ECX
    push EBX
    push EAX
    ; Clear registers
    xor EAX, EAX
    xor EBX, EBX
    xor ECX, ECX

    ; Calculate VGA position
    ; Determine vertical offset
    mov AL, [VGA_HRES]
    mov BL, [VGA_CURS_Y]
    mul EBX
    add EAX, [VGA_ADDR]
    movzx EBX, byte [VGA_CURS_X]
    add EAX, EBX
    mov ECX, EAX

    ; Write bytes to screen memory
    pop EAX
    mov AH, [VGA_ATTRIB]
    mov word [ECX], AX
    mov [VGA_LAST_ADDR], ECX
    push EAX
    ; Increment and see if we have overflowed the line
    ; Clear working registers EAX, EBX
    xor EAX, EAX
    xor EBX, EBX
    ; Move cursor variables
    mov AL, [VGA_CURS_X]
    ; Test to see if we overflowed the line
    add AL, 2
    mov [VGA_CURS_X], AL
    cmp AL, [VGA_HRES]
    jbe .next
    ; See if we have overflowed the screen
    inc byte [VGA_CURS_Y]
    mov byte [VGA_CURS_X], 2
    call TTY_TEST_SCREEN_OVERFLOW
    .next:
    ; Set word for nice blinking cursor
    mov word [ECX + 2], 0x8FDB
    pop EAX
    pop EBX
    pop ECX
    pop EDX
    ret

TTY_NEW_LINE:
    push EAX
    push EBX
    push ECX
    ; Remove cursor from previous line
    mov ECX, [VGA_LAST_ADDR]
    mov word [ECX + 2], 0x0000
    inc byte [VGA_CURS_Y]
    mov byte [VGA_CURS_X], 0
    call TTY_TEST_SCREEN_OVERFLOW
    pop ECX
    pop EBX
    pop EAX
    ret

TTY_PRINT_LINE:
    ; Prints null-termined string given in EAX
    push ESI
    mov ESI, EAX
    xor EAX, EAX
    cld
    .loop:
        lodsb
        ; Test for new line
        cmp AL, 0x0A
        je .newline
        test AL, AL
        jz .done
        call TTY_PRINT_CHAR
        jmp .loop
        .newline:
        call TTY_NEW_LINE
        jmp .loop
    .done:
    pop ESI
    ret

TTY_GET_KEY:
    ; Waits for key press and returns ASCII code in EAX
    xor EAX, EAX
    push EBX
    push ECX
    .loop:
        ; Test for keyboard input
        in AL, 0x64
        test AL, 1
        jz .loop
        ; Read data
        xor EAX, EAX
        in AL, 0x60
        ; Make sure it's a release event or it's a shift key being pressed
        cmp AL, 0x2A
        je .shift_down
        cmp AL, 0x36
        je .shift_down
        jmp .done1
        .shift_down:
        mov byte [TTY_SHIFT_ON], 1
        jmp .loop
        .done1:
        ; Test if key is a shift release
        cmp AL, 0xAA
        je .shift_up
        cmp AL, 0xB6
        je .shift_up
        jmp .done2
        .shift_up:
        mov byte [TTY_SHIFT_ON], 0
        jmp .loop
        .done2:
        test AL, 0x80
        jnz .loop

        ; Bounds check for table
        cmp AL, 0x58
        ja .loop

        movzx EAX, AL
        ; Determine table based on shift status
        xor EBX, EBX
        mov BL, [TTY_SHIFT_ON]
        cmp BL, 0
        je .lower
        mov ECX, scancode_to_ascii_shift
        jmp .done3
        .lower:
        mov ECX, scancode_to_ascii
        .done3:
        mov AL, [ECX + EAX]
        and EAX, 0x000000FF
    pop ECX
    pop EBX
    ret

section .data
scancode_to_ascii:
    db 0, 27, '1', '2', '3', '4', '5', '6', '7', '8', '9', '0', '-', '=', 8
    db 9, 'q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p', '[', ']', 13
    db 0, 'a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l', ';', "'", '`', 0
    db '\', 'z', 'x', 'c', 'v', 'b', 'n', 'm', ',', '.', '/', 0, '*', 0, ' '
    
scancode_to_ascii_shift:
    db 0, 27, '!', '@', '#', '$', '%', '^', '&', '*', '(', ')', '_', '+', 8
    db 9, 'Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I', 'O', 'P', '{', '}', 13
    db 0, 'A', 'S', 'D', 'F', 'G', 'H', 'J', 'K', 'L', ':', "'", '~', 0
    db '|', 'Z', 'X', 'C', 'V', 'B', 'N', 'M', '<', '>', '?', 0, '*', 0, ' '