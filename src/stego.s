.section .text

.equ MAX_EXTRACT_LEN, 100        // Limite maximo de caracteres exigido por el enunciado
.equ MAX_EXTRACT_SLOTS, 101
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
    mov x19, x0                  // x19 = longitud leida (sin '\0')

    // Limpiar posibles '\r' (0x0D) o '\n' (0x0A) residuales al final
    adrp x25, stego_msg_buf
    add x25, x25, :lo12:stego_msg_buf

.L_hide_trim_loop:
    cbz x19, .L_hide_trim_done
    sub x1, x19, #1
    ldrb w2, [x25, x1]
    cmp w2, #'\r'
    beq .L_hide_trim_pop
    cmp w2, #'\n'
    bne .L_hide_trim_done

.L_hide_trim_pop:
    strb wzr, [x25, x1]
    mov x19, x1
    b .L_hide_trim_loop

.L_hide_trim_done:
    // Bits necesarios: (longitud + 1 por '\0') * 8
    add x0, x19, #1
    lsl x0, x0, #3

    adrp x1, bmp_width
    add x1, x1, :lo12:bmp_width
    ldr w20, [x1]

    adrp x1, bmp_height
    add x1, x1, :lo12:bmp_height
    ldr w21, [x1]

    adrp x1, bmp_stride
    add x1, x1, :lo12:bmp_stride
    ldr w2, [x1]

    // Capacidad total en bytes de matriz (stride * height) -> bits (* 8)
    umull x3, w2, w21
    lsl x3, x3, #3

    cmp x0, x3
    bgt .L_hide_err_cap

    // Bytes utiles por fila (width * 3) para controlar el salto de padding
    mov w2, #3
    mul w22, w20, w2

    adrp x23, bmp_buffer
    add x23, x23, :lo12:bmp_buffer
    adrp x0, bmp_pixel_offset
    add x0, x0, :lo12:bmp_pixel_offset
    ldr w1, [x0]
    add x23, x23, x1

    adrp x0, bmp_padding
    add x0, x0, :lo12:bmp_padding
    ldr w24, [x0]

    mov w26, #0                  // contador de bytes utiles en la fila actual
    mov x4, #0                   // indice del caracter actual (incluye '\0' en x4 == x19)

.L_hide_char_loop:
    ldrb w5, [x25, x4]
    mov w6, #0                   // bit 0..7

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

    // Marco fijo de 64 bytes (alineado a 16):
    // [0..7]=x4, [8..15]=x5, [16..23]=x6, [24..31]=x7, [32..39]=x8, [40..47]=x9, [48]=char_buf
    sub sp, sp, #64
    stp x4, x5, [sp, #0]
    stp x6, x7, [sp, #16]
    stp x8, x9, [sp, #32]

    cbnz w6, .L_hide_print_byte
    adrp x0, msg_stego_hdr2_pre
    add x0, x0, :lo12:msg_stego_hdr2_pre
    bl print_str

    // Escribir 1 byte del caracter usando el slot fijo [sp, #48]
    ldr w1, [sp, #8]
    strb w1, [sp, #48]
    mov x0, #1
    add x1, sp, #48
    mov x2, #1
    mov x8, #64
    svc #0

    adrp x0, msg_stego_hdr2_mid
    add x0, x0, :lo12:msg_stego_hdr2_mid
    bl print_str

    ldr w0, [sp, #8]
    and w0, w0, #0xFF
    bl print_bin8

    adrp x0, msg_newline
    add x0, x0, :lo12:msg_newline
    bl print_str

.L_hide_print_byte:
    ldr w0, [sp, #32]
    and w0, w0, #0xFF
    bl print_bin8

    adrp x0, msg_stego_arrow
    add x0, x0, :lo12:msg_stego_arrow
    bl print_str

    ldr w0, [sp, #40]
    and w0, w0, #0xFF
    bl print_bin8

    adrp x0, msg_newline
    add x0, x0, :lo12:msg_newline
    bl print_str

    // Separador visual cada 3 bytes (w6 == 2 o w6 == 5)
    ldr w1, [sp, #16]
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
    add sp, sp, #64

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
    cmp w24, #MAX_EXTRACT_SLOTS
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
    cbz w25, .L_ext_success      // Si llego '\0' (incluso en indice 100), es valido
    cmp w24, #MAX_EXTRACT_LEN    // Ya leyo 100 chars no nulos y el 101 no fue '\0'
    beq .L_ext_err_no_msg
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