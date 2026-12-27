.section .text

// Constantes del sistema Linux (ARM64)
.equ AT_FDCWD,      -100         // Indica que openat usa el directorio actual si fuera relativa
.equ O_RDONLY,      0            // Abrir solo para lectura
.equ O_WRONLY,      1            // Abrir solo para escritura
.equ O_CREAT,       0x40         // Crear el archivo si no existe
.equ O_TRUNC,       0x200        // Truncar a 0 bytes si ya existia
.equ MODE_0644,     0x1A4        // Permisos rw-r--r-- (0644 en octal = 0x1A4 en hex)
.equ MAX_BMP_SIZE,  16777216     // 16 MB maximos (debe coincidir con bmp_buffer en data.s)

/*
 bmp_load_and_validate: abre, carga y valida un archivo BMP de 24 bits.
 Entrada: x0 = puntero a la ruta absoluta (cadena terminada en '\0')
 Salida:  x0 = 0 si todo fue valido, -1 si hubo algun error
 */

.global bmp_load_and_validate
bmp_load_and_validate:
    // PROLOGO AAPCS64: reservamos 48 bytes en el stack (siempre multiplo de 16)
    // Guardamos x29 (Frame Pointer), x30 (Link Register) y x19-x22 porque
    // los usaremos para conservar valores entre llamadas a syscalls/print_str.
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]

    // --- 1. Abrir el archivo con syscall openat (56) ---
    // En ARM64 no existe la syscall 'open', siempre se usa 'openat'.
    mov x1, x0                   // x1 = pathname (la ruta que llego en x0)
    mov x0, #AT_FDCWD            // x0 = dirfd (-100, obligatorio para openat)
    mov x2, #O_RDONLY            // x2 = flags (solo lectura)
    mov x3, #0                   // x3 = mode (0 porque no estamos creando archivo)
    mov x8, #56                  // x8 = numero de syscall openat en AArch64
    svc #0                       // invocamos al kernel de Linux

    // Verificar si openat fallo (en Linux, los errores retornan valor negativo)
    cmp x0, #0                   // comparamos el file descriptor (fd) con 0
    blt .L_err_open              // si fd < 0, no existe o no hay permisos
    mov x19, x0                  // guardamos el fd en x19 (callee-saved)

    // --- 2. Leer el archivo completo a bmp_buffer ---
    // adrp + add :lo12: obtiene la direccion completa de 64 bits de un simbolo
    adrp x20, bmp_buffer         // x20 = pagina base de bmp_buffer
    add x20, x20, :lo12:bmp_buffer // x20 = direccion exacta de bmp_buffer
    mov x21, #0                  // x21 = total de bytes leidos hasta ahora

.L_read_loop:
    // read(fd, buf, count) puede retornar menos bytes de los pedidos en una sola
    // llamada, por eso siempre es buena practica usar un bucle hasta EOF (0).
    mov x0, x19                  // x0 = fd guardado
    add x1, x20, x21             // x1 = bmp_buffer + bytes_ya_leidos
    mov x2, #MAX_BMP_SIZE        // x2 = capacidad total del buffer
    sub x2, x2, x21              // x2 = espacio restante disponible
    cbz x2, .L_close_err_size    // si el buffer se lleno (espacio = 0), salir con error
    mov x8, #63                  // x8 = syscall read
    svc #0                       // invocamos al kernel

    cmp x0, #0                   // ¿cuantos bytes se leyeron?
    blt .L_close_err_size        // si < 0, error de lectura
    beq .L_read_done             // si == 0, llegamos a EOF (fin de archivo)
    add x21, x21, x0             // sumamos los bytes leidos al total
    b .L_read_loop               // seguir leyendo

.L_read_done:
    // Cerramos el archivo apenas terminamos de leerlo (syscall close = 57)
    mov x0, x19                  // x0 = fd
    mov x8, #57                  // x8 = syscall close
    svc #0

    // Validamos que el archivo tenga al menos los 54 bytes de la cabecera BMP
    cmp x21, #54                 // ¿bytes leidos < 54?
    blt .L_err_size              // si es menor, ni siquiera tiene cabecera completa

    // Guardamos el tamaño total del archivo en la variable global bmp_file_size
    adrp x0, bmp_file_size
    add x0, x0, :lo12:bmp_file_size
    str x21, [x0]                // store register (64 bits)

    // --- 3. Validar la firma "BM" en offset 0x00 (2 bytes) ---
    // En Little-Endian, 'B' (0x42) esta en el byte 0 y 'M' (0x4D) en el byte 1.
    // Al leer 2 bytes juntos con ldrh, el valor entero es 0x4D42.
    ldrh w0, [x20, #0x00]        // load halfword (16 bits sin signo) desde offset 0x00
    mov w1, #0x4D42              // 'M' << 8 | 'B'
    cmp w0, w1                   // comparamos firma leida vs 0x4D42
    bne .L_err_bm                // si no son iguales, no es un BMP valido

    // --- 4. Leer y validar el offset de pixeles (0x0A, 4 bytes) ---
    ldr w22, [x20, #0x0A]        // load word (32 bits) desde offset 0x0A
    cmp w22, #54                 // debe ser al menos 54 (14 fileheader + 40 infoheader)
    blt .L_err_offset
    cmp x22, x21                 // tampoco puede superar el tamaño real del archivo
    bge .L_err_offset

    adrp x0, bmp_pixel_offset
    add x0, x0, :lo12:bmp_pixel_offset
    str w22, [x0]                // guardamos offset de pixeles

    // --- 5. Validar bits por pixel (0x1C, 2 bytes) == 24 ---
    ldrh w0, [x20, #0x1C]        // leemos 16 bits sin signo desde offset 0x1C
    cmp w0, #24                  // exigencia del enunciado: solo 24 bpp
    bne .L_err_bpp

    // --- 6. Validar compresion (0x1E, 4 bytes) == 0 (BI_RGB) ---
    ldr w0, [x20, #0x1E]         // leemos 32 bits desde offset 0x1E
    cmp w0, #0                   // exigencia del enunciado: sin compresion
    bne .L_err_comp

    // --- 7. Leer y validar ancho (0x12, 4 bytes) y alto (0x16, 4 bytes) ---
    ldr w1, [x20, #0x12]         // w1 = ancho en pixeles
    cmp w1, #0                   // ¿ancho <= 0?
    ble .L_err_dim               // si es 0 o negativo, error

    ldr w2, [x20, #0x16]         // w2 = alto en pixeles
    cmp w2, #0                   // ¿alto == 0?
    beq .L_err_dim               // alto 0 es invalido
    // Si alto es negativo (imagen almacenada de arriba hacia abajo), usamos valor absoluto
    bgt .L_height_pos
    neg w2, w2                   // w2 = -w2 (valor absoluto del alto)
.L_height_pos:

    // Guardar ancho y alto absoluto en .bss
    adrp x0, bmp_width
    add x0, x0, :lo12:bmp_width
    str w1, [x0]

    adrp x0, bmp_height
    add x0, x0, :lo12:bmp_height
    str w2, [x0]

    // --- 8. Calcular stride y padding (evita division usando mascara AND) ---
    // Formula: stride = 4 * floor((ancho * 3 + 3) / 4)
    mov w3, #3
    mul w4, w1, w3               // w4 = ancho * 3 (bytes utiles de color por fila)
    add w5, w4, #3               // w5 = (ancho * 3) + 3
    and w5, w5, #-4              // limpia los 2 bits bajos = redondear hacia abajo a multiplo de 4
    sub w6, w5, w4               // w6 = padding = stride - (ancho * 3) -> siempre 0, 1, 2 o 3

    // Guardar stride y padding en .bss
    adrp x0, bmp_stride
    add x0, x0, :lo12:bmp_stride
    str w5, [x0]

    adrp x0, bmp_padding
    add x0, x0, :lo12:bmp_padding
    str w6, [x0]

    // Mensaje de confirmacion
    adrp x0, msg_bmp_ok
    add x0, x0, :lo12:msg_bmp_ok
    bl print_str

    mov x0, #0                   // retorno 0 = exito
    b .L_epilogue

// --- Bloques de manejo de errores ---
.L_close_err_size:
    mov x0, x19                  // cerramos fd antes de retornar error
    mov x8, #57
    svc #0
.L_err_size:
    adrp x0, msg_err_size
    add x0, x0, :lo12:msg_err_size
    bl print_str
    mov x0, #-1
    b .L_epilogue

.L_err_open:
    adrp x0, msg_err_open
    add x0, x0, :lo12:msg_err_open
    bl print_str
    mov x0, #-1
    b .L_epilogue

.L_err_bm:
    adrp x0, msg_err_bm
    add x0, x0, :lo12:msg_err_bm
    bl print_str
    mov x0, #-1
    b .L_epilogue

.L_err_offset:
    adrp x0, msg_err_offset
    add x0, x0, :lo12:msg_err_offset
    bl print_str
    mov x0, #-1
    b .L_epilogue

.L_err_bpp:
    adrp x0, msg_err_bpp
    add x0, x0, :lo12:msg_err_bpp
    bl print_str
    mov x0, #-1
    b .L_epilogue

.L_err_comp:
    adrp x0, msg_err_comp
    add x0, x0, :lo12:msg_err_comp
    bl print_str
    mov x0, #-1
    b .L_epilogue

.L_err_dim:
    adrp x0, msg_err_dim
    add x0, x0, :lo12:msg_err_dim
    bl print_str
    mov x0, #-1

.L_epilogue:
    // EPILOGO AAPCS64: restauramos registros en orden inverso y liberamos stack
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #48
    ret


/*
 bmp_save_file: escribe bmp_buffer completo en un archivo de salida nuevo.
 Entrada: x0 = puntero a la ruta del archivo de salida (terminada en '\0')
 Salida:  x0 = 0 si se guardo correctamente, -1 si hubo error
*/
.global bmp_save_file
bmp_save_file:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    str x21, [sp, #32]

    // Abrir/crear archivo con openat (O_WRONLY | O_CREAT | O_TRUNC)
    mov x1, x0                   // x1 = ruta de salida
    mov x0, #AT_FDCWD            // x0 = -100
    mov x2, #(O_WRONLY | O_CREAT | O_TRUNC) // flags de escritura y creacion
    mov x3, #MODE_0644           // permisos 0644 (rw-r--r--)
    mov x8, #56                  // syscall openat
    svc #0

    cmp x0, #0
    blt .L_save_err
    mov x19, x0                  // x19 = fd de salida

    // Cargar direccion del buffer y tamaño total del archivo
    adrp x20, bmp_buffer
    add x20, x20, :lo12:bmp_buffer
    adrp x0, bmp_file_size
    add x0, x0, :lo12:bmp_file_size
    ldr x21, [x0]                // x21 = total de bytes a escribir

    // Escribir todo el archivo (syscall write = 64)
    mov x0, x19                  // x0 = fd
    mov x1, x20                  // x1 = puntero al buffer
    mov x2, x21                  // x2 = numero de bytes
    mov x8, #64                  // syscall write
    svc #0

    cmp x0, x21                  // verificar si se escribieron todos los bytes
    bne .L_save_close_err

    // Cerrar archivo de salida
    mov x0, x19
    mov x8, #57                  // syscall close
    svc #0

    mov x0, #0                   // retorno 0 = exito
    b .L_save_epilogue

.L_save_close_err:
    mov x0, x19
    mov x8, #57
    svc #0
.L_save_err:
    mov x0, #-1                  // retorno -1 = error

.L_save_epilogue:
    ldr x21, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #48
    ret