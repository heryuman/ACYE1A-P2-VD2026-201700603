.section .text

/*
 print_rgb_tuple: imprime "(R, G, B)\n"
 Entrada: w0 = R, w1 = G, w2 = B
*/
print_rgb_tuple:
    // PROLOGO AAPCS64: guardamos x29, x30 y x19-x21 (32 bytes -> multiplo de 16)
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    str x21, [sp, #32]

    // Guardamos R, G, B en registros callee-saved para que no se pierdan al llamar print_str
    mov w19, w0
    mov w20, w1
    mov w21, w2

    mov w0, w19                  // imprimimos R
    uxtw x0, w0                  // extendemos sin signo de 32 a 64 bits para print_int
    bl print_int

    adrp x0, msg_comma
    add x0, x0, :lo12:msg_comma
    bl print_str

    mov w0, w20                  // imprimimos G
    uxtw x0, w0
    bl print_int

    adrp x0, msg_comma
    add x0, x0, :lo12:msg_comma
    bl print_str

    mov w0, w21                  // imprimimos B
    uxtw x0, w0
    bl print_int

    adrp x0, msg_close_paren
    add x0, x0, :lo12:msg_close_paren
    bl print_str

    // EPILOGO
    ldr x21, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #48
    ret


/*
 print_pixel_step: imprime "Etiqueta S = <sum> | +512 = <rnd> | >>10 = <shf> | Saturado = <clamped>\n"
 Entrada: x0 = puntero a etiqueta ("R': S = ", etc.)
          w1 = S (suma acumulada)
          w2 = S + 512 (redondeado)
          w3 = (S + 512) >> 10
          w4 = valor saturado [0, 255]
*/
print_pixel_step:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]

    mov w19, w1                  // S
    mov w20, w2                  // S + 512
    mov w21, w3                  // >> 10
    mov w22, w4                  // saturado

    bl print_str                 // imprime la etiqueta que llego en x0

    uxtw x0, w19                 // imprime S
    bl print_int

    adrp x0, msg_step_round
    add x0, x0, :lo12:msg_step_round
    bl print_str
    uxtw x0, w20                 // imprime S + 512
    bl print_int

    adrp x0, msg_step_shift
    add x0, x0, :lo12:msg_step_shift
    bl print_str
    uxtw x0, w21                 // imprime >> 10
    bl print_int

    adrp x0, msg_step_clamp
    add x0, x0, :lo12:msg_step_clamp
    bl print_str
    uxtw x0, w22                 // imprime valor saturado
    bl print_int

    adrp x0, msg_newline
    add x0, x0, :lo12:msg_newline
    bl print_str

    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #48
    ret
  


/* 
apply_sepia: aplica el filtro Sepia (factor 1024) a toda la imagen en memoria /
             y la guarda en "salida_sepia.bmp".
Entrada: ninguna (usa variables globales de bmp.s)
*/
.global apply_sepia
apply_sepia:
    // PROLOGO AAPCS64: reservamos 80 bytes para guardar x29, x30 y x19-x26
    stp x29, x30, [sp, #-80]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
    stp x25, x26, [sp, #64]

    // Cargamos puntero al inicio de los pixeles: bmp_buffer + bmp_pixel_offset
    adrp x19, bmp_buffer
    add x19, x19, :lo12:bmp_buffer
    adrp x0, bmp_pixel_offset
    add x0, x0, :lo12:bmp_pixel_offset
    ldr w1, [x0]                 // w1 = offset (usualmente 54)
    add x19, x19, x1             // x19 = puntero actual a la matriz de pixeles

    // Cargamos dimensiones y padding
    adrp x0, bmp_width
    add x0, x0, :lo12:bmp_width
    ldr w20, [x0]                // w20 = ancho (columnas)

    adrp x0, bmp_height
    add x0, x0, :lo12:bmp_height
    ldr w21, [x0]                // w21 = alto (filas)

    adrp x0, bmp_padding
    add x0, x0, :lo12:bmp_padding
    ldr w22, [x0]                // w22 = bytes de relleno por fila (0..3)

    mov w23, #1                  // w23 = bandera primer pixel (1 = imprimir pasos, 0 = no)
    mov w24, #0                  // w24 = contador de filas (y)

.L_sepia_row:
    cmp w24, w21                 // ¿ya recorrimos todas las filas?
    bge .L_sepia_done
    mov w25, #0                  // w25 = contador de columnas (x)

.L_sepia_col:
    cmp w25, w20                 // ¿terminamos los pixeles de esta fila?
    bge .L_sepia_next_row

    // Leer el pixel actual en orden BMP: B (offset 0), G (offset 1), R (offset 2)
    ldrb w1, [x19, #0]           // w1 = B (0..255 sin signo)
    ldrb w2, [x19, #1]           // w2 = G (0..255 sin signo)
    ldrb w3, [x19, #2]           // w3 = R (0..255 sin signo)

    // --- Calculo R' = ((402*R + 787*G + 194*B) + 512) >> 10 ---
    mov w4, #402
    mul w5, w3, w4               // w5 = 402 * R
    mov w4, #787
    mul w6, w2, w4               // w6 = 787 * G
    add w5, w5, w6               // w5 = 402*R + 787*G
    mov w4, #194
    mul w6, w1, w4               // w6 = 194 * B
    add w7, w5, w6               // w7 = S_R
    add w8, w7, #512             // w8 = S_R + 512 (redondeo al entero mas cercano)
    lsr w9, w8, #10              // w9 = (S_R + 512) >> 10 (division entre 1024)
    mov w4, #255
    cmp w9, #255                 // saturacion superior: si R' > 255, dejar en 255
    csel w10, w4, w9, gt         // w10 = R' saturado

    // --- Calculo G' = ((357*R + 702*G + 172*B) + 512) >> 10 ---
    mov w4, #357
    mul w5, w3, w4               // w5 = 357 * R
    mov w4, #702
    mul w6, w2, w4               // w6 = 702 * G
    add w5, w5, w6
    mov w4, #172
    mul w6, w1, w4               // w6 = 172 * B
    add w11, w5, w6              // w11 = S_G
    add w12, w11, #512           // w12 = S_G + 512
    lsr w13, w12, #10            // w13 = (S_G + 512) >> 10
    mov w4, #255
    cmp w13, #255
    csel w14, w4, w13, gt        // w14 = G' saturado

    // --- Calculo B' = ((279*R + 547*G + 134*B) + 512) >> 10 ---
    mov w4, #279
    mul w5, w3, w4               // w5 = 279 * R
    mov w4, #547
    mul w6, w2, w4               // w6 = 547 * G
    add w5, w5, w6
    mov w4, #134
    mul w6, w1, w4               // w6 = 134 * B
    add w15, w5, w6              // w15 = S_B
    add w16, w15, #512           // w16 = S_B + 512
    lsr w17, w16, #10            // w17 = (S_B + 512) >> 10
    mov w4, #255
    cmp w17, #255
    csel w26, w4, w17, gt        // w26 = B' saturado

    // Escribir el pixel transformado en orden BMP: B', G', R'
    strb w26, [x19, #0]          // guardar B'
    strb w14, [x19, #1]          // guardar G'
    strb w10, [x19, #2]          // guardar R'

    // Si es el primer pixel (w23 == 1), imprimir todos los pasos matematicos
    cbz w23, .L_sepia_skip_log
    mov w23, #0                  // apagar bandera para no imprimir los demas pixeles

    // Guardamos los resultados calculados en el stack porque print_str puede usar w1-w17
    sub sp, sp, #64
    stp w3, w2, [sp, #0]         // R, G
    stp w1, w7, [sp, #8]         // B, S_R
    stp w8, w9, [sp, #16]        // S_R+512, R'>>10
    stp w10, w11, [sp, #24]      // R' sat, S_G
    stp w12, w13, [sp, #32]      // S_G+512, G'>>10
    stp w14, w15, [sp, #40]      // G' sat, S_B
    stp w16, w17, [sp, #48]      // S_B+512, B'>>10
    str w26, [sp, #56]           // B' sat

    adrp x0, msg_hdr_sepia
    add x0, x0, :lo12:msg_hdr_sepia
    bl print_str

    adrp x0, msg_rgb_init
    add x0, x0, :lo12:msg_rgb_init
    bl print_str
    ldr w0, [sp, #0]             // R
    ldr w1, [sp, #4]             // G
    ldr w2, [sp, #8]             // B
    bl print_rgb_tuple

    adrp x0, msg_dot_r
    add x0, x0, :lo12:msg_dot_r
    ldr w1, [sp, #12]            // S_R
    ldr w2, [sp, #16]            // S_R+512
    ldr w3, [sp, #20]            // >>10
    ldr w4, [sp, #24]            // R' sat
    bl print_pixel_step

    adrp x0, msg_dot_g
    add x0, x0, :lo12:msg_dot_g
    ldr w1, [sp, #28]            // S_G
    ldr w2, [sp, #32]            // S_G+512
    ldr w3, [sp, #36]            // >>10
    ldr w4, [sp, #40]            // G' sat
    bl print_pixel_step

    adrp x0, msg_dot_b
    add x0, x0, :lo12:msg_dot_b
    ldr w1, [sp, #44]            // S_B
    ldr w2, [sp, #48]            // S_B+512
    ldr w3, [sp, #52]            // >>10
    ldr w4, [sp, #56]            // B' sat
    bl print_pixel_step

    adrp x0, msg_rgb_final
    add x0, x0, :lo12:msg_rgb_final
    bl print_str
    ldr w0, [sp, #24]            // R'
    ldr w1, [sp, #40]            // G'
    ldr w2, [sp, #56]            // B'
    bl print_rgb_tuple

    add sp, sp, #64              // liberar espacio temporal del stack

.L_sepia_skip_log:
    add x19, x19, #3             // avanzar 3 bytes al siguiente pixel
    add w25, w25, #1             // x++
    b .L_sepia_col

.L_sepia_next_row:
    add x19, x19, x22            // saltar bytes de padding al final de la fila
    add w24, w24, #1             // y++
    b .L_sepia_row

.L_sepia_done:
    // Guardar la imagen resultante en "salida_sepia.bmp" sin modificar el original
    adrp x0, out_sepia
    add x0, x0, :lo12:out_sepia
    bl bmp_save_file
    cmp x0, #0
    bne .L_sepia_err

    adrp x0, msg_filter_ok
    add x0, x0, :lo12:msg_filter_ok
    bl print_str
    adrp x0, out_sepia
    add x0, x0, :lo12:out_sepia
    bl print_str
    adrp x0, msg_newline
    add x0, x0, :lo12:msg_newline
    bl print_str
    b .L_sepia_epilogue

.L_sepia_err:
    adrp x0, msg_filter_err
    add x0, x0, :lo12:msg_filter_err
    bl print_str

.L_sepia_epilogue:
    ldp x25, x26, [sp, #64]
    ldp x23, x24, [sp, #48]
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #80
    ret


/*
 apply_grayscale: aplica Escala de Grises (306*R + 601*G + 117*B + 512) >> 10
                  y guarda el resultado en "salida_grises.bmp". 
*/

.global apply_grayscale
apply_grayscale:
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
    ldr w20, [x0]

    adrp x0, bmp_height
    add x0, x0, :lo12:bmp_height
    ldr w21, [x0]

    adrp x0, bmp_padding
    add x0, x0, :lo12:bmp_padding
    ldr w22, [x0]

    mov w23, #1                  // bandera primer pixel
    mov w24, #0                  // y = 0

.L_gray_row:
    cmp w24, w21
    bge .L_gray_done
    mov w25, #0                  // x = 0

.L_gray_col:
    cmp w25, w20
    bge .L_gray_next_row

    ldrb w1, [x19, #0]           // B
    ldrb w2, [x19, #1]           // G
    ldrb w3, [x19, #2]           // R

    // Y = ((306*R + 601*G + 117*B) + 512) >> 10
    mov w4, #306
    mul w5, w3, w4               // 306 * R
    mov w4, #601
    mul w6, w2, w4               // 601 * G
    add w5, w5, w6
    mov w4, #117
    mul w6, w1, w4               // 117 * B
    add w7, w5, w6               // w7 = S
    add w8, w7, #512             // w8 = S + 512
    lsr w9, w8, #10              // w9 = Y = (S + 512) >> 10
    mov w4, #255
    cmp w9, #255
    csel w10, w4, w9, gt         // w10 = Y saturado (306+601+117=1024, siempre <=255)

    // En escala de grises R' = G' = B' = Y
    strb w10, [x19, #0]
    strb w10, [x19, #1]
    strb w10, [x19, #2]

    cbz w23, .L_gray_skip_log
    mov w23, #0

    sub sp, sp, #32
    stp w3, w2, [sp, #0]         // R, G
    stp w1, w7, [sp, #8]         // B, S
    stp w8, w9, [sp, #16]        // S+512, >>10
    str w10, [sp, #24]           // Y sat

    adrp x0, msg_hdr_gray
    add x0, x0, :lo12:msg_hdr_gray
    bl print_str

    adrp x0, msg_rgb_init
    add x0, x0, :lo12:msg_rgb_init
    bl print_str
    ldr w0, [sp, #0]
    ldr w1, [sp, #4]
    ldr w2, [sp, #8]
    bl print_rgb_tuple

    adrp x0, msg_dot_r
    add x0, x0, :lo12:msg_dot_r
    ldr w1, [sp, #12]
    ldr w2, [sp, #16]
    ldr w3, [sp, #20]
    ldr w4, [sp, #24]
    bl print_pixel_step

    adrp x0, msg_rgb_final
    add x0, x0, :lo12:msg_rgb_final
    bl print_str
    ldr w0, [sp, #24]
    mov w1, w0
    mov w2, w0
    bl print_rgb_tuple

    add sp, sp, #32

.L_gray_skip_log:
    add x19, x19, #3
    add w25, w25, #1
    b .L_gray_row_continue

.L_gray_row_continue:
    b .L_gray_col

.L_gray_next_row:
    add x19, x19, x22            // saltar padding
    add w24, w24, #1
    b .L_gray_row

.L_gray_done:
    adrp x0, out_gray
    add x0, x0, :lo12:out_gray
    bl bmp_save_file
    cmp x0, #0
    bne .L_gray_err

    adrp x0, msg_filter_ok
    add x0, x0, :lo12:msg_filter_ok
    bl print_str
    adrp x0, out_gray
    add x0, x0, :lo12:out_gray
    bl print_str
    adrp x0, msg_newline
    add x0, x0, :lo12:msg_newline
    bl print_str
    b .L_gray_epilogue

.L_gray_err:
    adrp x0, msg_filter_err
    add x0, x0, :lo12:msg_filter_err
    bl print_str

.L_gray_epilogue:
    ldp x25, x26, [sp, #64]
    ldp x23, x24, [sp, #48]
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #80
    ret


/*
 apply_negative: invierte cada canal con XOR 0xFF (equivalente a 255 - canal)
                 y guarda el resultado en "salida_negativo.bmp".
*/
.global apply_negative
apply_negative:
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
    ldr w20, [x0]

    adrp x0, bmp_height
    add x0, x0, :lo12:bmp_height
    ldr w21, [x0]

    adrp x0, bmp_padding
    add x0, x0, :lo12:bmp_padding
    ldr w22, [x0]

    mov w23, #1                  // bandera primer pixel
    mov w24, #0                  // y = 0

.L_neg_row:
    cmp w24, w21
    bge .L_neg_done
    mov w25, #0                  // x = 0

.L_neg_col:
    cmp w25, w20
    bge .L_neg_next_row

    ldrb w1, [x19, #0]           // B
    ldrb w2, [x19, #1]           // G
    ldrb w3, [x19, #2]           // R

    // Inversion en complemento a uno: XOR con 0xFF
    eor w4, w1, #0xFF            // B' = 255 - B
    eor w5, w2, #0xFF            // G' = 255 - G
    eor w6, w3, #0xFF            // R' = 255 - R

    strb w4, [x19, #0]
    strb w5, [x19, #1]
    strb w6, [x19, #2]

    cbz w23, .L_neg_skip_log
    mov w23, #0

    sub sp, sp, #32
    stp w3, w2, [sp, #0]         // R, G inicial
    stp w1, w6, [sp, #8]         // B inicial, R' final
    stp w5, w4, [sp, #16]        // G' final, B' final

    adrp x0, msg_hdr_neg
    add x0, x0, :lo12:msg_hdr_neg
    bl print_str

    adrp x0, msg_rgb_init
    add x0, x0, :lo12:msg_rgb_init
    bl print_str
    ldr w0, [sp, #0]
    ldr w1, [sp, #4]
    ldr w2, [sp, #8]
    bl print_rgb_tuple

    adrp x0, msg_rgb_final
    add x0, x0, :lo12:msg_rgb_final
    bl print_str
    ldr w0, [sp, #12]
    ldr w1, [sp, #16]
    ldr w2, [sp, #20]
    bl print_rgb_tuple

    add sp, sp, #32

.L_neg_skip_log:
    add x19, x19, #3
    add w25, w25, #1
    b .L_neg_col

.L_neg_next_row:
    add x19, x19, x22            // saltar padding
    add w24, w24, #1
    b .L_neg_row

.L_neg_done:
    adrp x0, out_neg
    add x0, x0, :lo12:out_neg
    bl bmp_save_file
    cmp x0, #0
    bne .L_neg_err

    adrp x0, msg_filter_ok
    add x0, x0, :lo12:msg_filter_ok
    bl print_str
    adrp x0, out_neg
    add x0, x0, :lo12:out_neg
    bl print_str
    adrp x0, msg_newline
    add x0, x0, :lo12:msg_newline
    bl print_str
    b .L_neg_epilogue

.L_neg_err:
    adrp x0, msg_filter_err
    add x0, x0, :lo12:msg_filter_err
    bl print_str

.L_neg_epilogue:
    ldp x25, x26, [sp, #64]
    ldp x23, x24, [sp, #48]
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #80
    ret