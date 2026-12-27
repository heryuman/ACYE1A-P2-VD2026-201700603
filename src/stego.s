.section .text

.equ MAX_EXTRACT_LEN, 100        // Limite maximo de caracteres exigido por el enunciado

// -----------------------------------------------------------------------------
// hide_message: solicita un texto ASCII, valida capacidad, lo oculta usando LSB
//               respetando el padding por fila y guarda en "salida_estego.bmp".
// Entrada: ninguna (usa bmp_buffer y metadatos globales de bmp.s)
// -----------------------------------------------------------------------------
.global hide_message
hide_message:
    stp x29, x30, [sp, #-80]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
    stp x25, x26, [sp, #64]

    adrp x0, msg_prompt_secret
    add x0, x0, :lo12:msg_prompt_secret
    bl print_str

    adrp x0, stego_msg_buf
    add x0, x0, :lo12:stego_msg_buf
    mov x1, #101
    bl read_line
    mov x19, x0

    add x0, x19, #1
    lsl x0, x0, #3

    adrp x1, bmp_width
    add x1, x1, :lo12:bmp_width
    ldr w20, [x1]

    adrp x1, bmp_height
    add x1, x1, :lo12:bmp_height
    ldr w21, [x1]

    mov w2, #3
    mul w22, w20, w2
    umull x3, w22, w21

    cmp x0, x3
    bgt .L_hide_err_cap

    adrp x23, bmp_buffer
    add x23, x23, :lo12:bmp_buffer
    adrp x0, bmp_pixel_offset
    add x0, x0, :lo12:bmp_pixel_offset
    ldr w1, [x0]
    add x23, x23, x1

    adrp x0, bmp_padding
    add x0, x0, :lo12:bmp_padding
    ldr w24, [x0]

    adrp x25, stego_msg_buf
    add x25, x25, :lo12:stego_msg_buf

    mov w26, #0
    mov x4, #0

.L_hide_char_loop:
    ldrb w5, [x25, x4]
    mov w6, #0

.L_hide_bit_loop:
    cmp w6, #8
    bge .L_hide_next_char

    lsr w7, w5, w6
    and w7, w7, #1

    ldrb w8, [x23]
    and w9, w8, #0xFE
    orr w9, w9, w7
    strb w9, [x23], #1

    // Si estamos en la segunda letra (x4 == 1), imprimir en formato legible
    cmp x4, #1
    bne .L_hide_skip_log

    sub sp, sp, #48
    stp x4, x5, [sp, #0]
    stp x6, x7, [sp, #16]
    stp x8, x9, [sp, #32]

    // Encabezado: Segunda letra: 'o' > 01101111
    cbnz w6, .L_hide_print_byte
    adrp x0, msg_stego_hdr2_pre
    add x0, x0, :lo12:msg_stego_hdr2_pre
    bl print_str

    // Imprimir el caracter (1 byte via write)
    sub sp, sp, #16
    ldr x1, [sp, #16]            // x5 (caracter)
    strb w1, [sp]
    mov x0, #1
    mov x1, sp
    mov x2, #1
    mov x8, #64
    svc #0
    add sp, sp, #16

    adrp x0, msg_stego_hdr2_mid
    add x0, x0, :lo12:msg_stego_hdr2_mid
    bl print_str

    ldr x0, [sp, #8]             // x5 (caracter)
    and w0, w0, #0xFF
    bl print_bin8

    adrp x0, msg_newline
    add x0, x0, :lo12:msg_newline
    bl print_str

.L_hide_print_byte:
    ldr x0, [sp, #32]            // w8 (byte original)
    and w0, w0, #0xFF
    bl print_bin8

    adrp x0, msg_stego_arrow
    add x0, x0, :lo12:msg_stego_arrow
    bl print_str

    ldr x0, [sp, #40]            // w9 (byte nuevo)
    and w0, w0, #0xFF
    bl print_bin8

    adrp x0, msg_newline
    add x0, x0, :lo12:msg_newline
    bl print_str

    // Separador visual cada 3 bytes (w6 == 2 o w6 == 5)
    ldr x1, [sp, #16]            // w6
    cmp w1, #2
    beq .L_hide_print_sep
    cmp w1, #5
    bne .L_hide_after_sep

.L_hide_print_sep:
    adrp x0, msg_stego_sep
    add x0, x0, :lo12:msg_stego_sep
    bl print_str

.L_hide_after_sep:
    ldp x8, x9, [sp, #32]
    ldp x6, x7, [sp, #16]
    ldp x4, x5, [sp, #0]
    add sp, sp, #48

.L_hide_skip_log:
    add w26, w26, #1
    cmp w26, w22
    bne .L_hide_no_pad
    add x23, x23, x24
    mov w26, #0

.L_hide_no_pad:
    add w6, w6, #1
    b .L_hide_bit_loop

.L_hide_next_char:
    cmp x4, x19
    beq .L_hide_save
    add x4, x4, #1
    b .L_hide_char_loop

.L_hide_save:
    adrp x0, out_stego
    add x0, x0, :lo12:out_stego
    bl bmp_save_file
    cmp x0, #0
    bne .L_hide_err_save

    adrp x0, msg_hide_ok
    add x0, x0, :lo12:msg_hide_ok
    bl print_str
    adrp x0, out_stego
    add x0, x0, :lo12:out_stego
    bl print_str
    adrp x0, msg_newline
    add x0, x0, :lo12:msg_newline
    bl print_str
    b .L_hide_epilogue

.L_hide_err_cap:
    adrp x0, msg_err_capacity
    add x0, x0, :lo12:msg_err_capacity
    bl print_str
    b .L_hide_epilogue

.L_hide_err_save:
    adrp x0, msg_hide_err
    add x0, x0, :lo12:msg_hide_err
    bl print_str

.L_hide_epilogue:
    ldp x25, x26, [sp, #64]
    ldp x23, x24, [sp, #48]
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #80
    ret

// -----------------------------------------------------------------------------
// extract_message: lee los bits LSB en bloques de 8 bytes respetando el padding,
//                  reconstruye los caracteres ASCII hasta encontrar '\0' o
//                  alcanzar el limite de 100 caracteres, e imprime el mensaje.
// Entrada: ninguna (usa bmp_buffer y metadatos globales de bmp.s)
// -----------------------------------------------------------------------------
.global extract_message
extract_message:
    stp x29, x30, [sp, #-80]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
    stp x25, x26, [sp, #64]

    adrp x19, bmp_buffer
    add x19, x19, :lo12:bmp_buffer
    adrp x0, bmp_pixel_offset
    add x0, x0, :lo12:bmp_pixel_offset
    ldr w1, [x0]
    add x19, x19, x1

    adrp x0, bmp_width
    add x0, x0, :lo12:bmp_width
    ldr w1, [x0]
    mov w2, #3
    mul w20, w1, w2

    adrp x0, bmp_padding
    add x0, x0, :lo12:bmp_padding
    ldr w21, [x0]

    adrp x22, stego_msg_buf
    add x22, x22, :lo12:stego_msg_buf

    mov w23, #0
    mov w24, #0

.L_ext_char_loop:
    cmp w24, #MAX_EXTRACT_LEN
    bge .L_ext_err_no_msg

    mov w25, #0
    mov w26, #0

.L_ext_bit_loop:
    cmp w26, #8
    bge .L_ext_char_done

    ldrb w1, [x19], #1
    and w1, w1, #1
    lsl w1, w1, w26
    orr w25, w25, w1

    add w23, w23, #1
    cmp w23, w20
    bne .L_ext_no_pad
    add x19, x19, x21
    mov w23, #0

.L_ext_no_pad:
    add w26, w26, #1
    b .L_ext_bit_loop

.L_ext_char_done:
    strb w25, [x22, x24]
    cbz w25, .L_ext_success
    add w24, w24, #1
    b .L_ext_char_loop

.L_ext_success:
    adrp x0, msg_extract_hdr
    add x0, x0, :lo12:msg_extract_hdr
    bl print_str

    adrp x0, stego_msg_buf
    add x0, x0, :lo12:stego_msg_buf
    bl print_str

    adrp x0, msg_newline
    add x0, x0, :lo12:msg_newline
    bl print_str
    b .L_ext_epilogue

.L_ext_err_no_msg:
    adrp x0, msg_err_no_msg
    add x0, x0, :lo12:msg_err_no_msg
    bl print_str

.L_ext_epilogue:
    ldp x25, x26, [sp, #64]
    ldp x23, x24, [sp, #48]
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #80
    ret