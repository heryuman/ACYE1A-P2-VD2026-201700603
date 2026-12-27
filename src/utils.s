.section .text

// ------------------------------------------------------------
// print_str: imprime una cadena terminada en '\0' en stdout
// Entrada: x0 = puntero a la cadena
// ------------------------------------------------------------
.global print_str
print_str:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x19, [sp, #16]

    mov x19, x0                  // guardar puntero original en x19
    mov x2, #0                   // contador de longitud

.L_pstr_len:
    ldrb w3, [x19, x2]
    cbz w3, .L_pstr_write
    add x2, x2, #1
    b .L_pstr_len

.L_pstr_write:
    cbz x2, .L_pstr_done         // si la cadena esta vacia, no llamar a write
    mov x0, #1                   // fd = stdout
    mov x1, x19                  // buf = cadena
    mov x8, #64                  // syscall write (ARM64 Linux)
    svc #0

.L_pstr_done:
    ldr x19, [sp, #16]
    ldp x29, x30, [sp], #32
    ret


// ------------------------------------------------------------
// read_line: lee una linea desde stdin (hasta max_len-1 chars),
//            elimina '\n' final y agrega '\0'.
// Entrada: x0 = buffer destino, x1 = capacidad maxima del buffer
// Salida:  x0 = longitud de la cadena leida (sin '\0')
// ------------------------------------------------------------
.global read_line
read_line:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    str x21, [sp, #32]

    mov x19, x0                  // buffer destino
    mov x20, x1                  // capacidad maxima
    mov x21, #0                  // indice actual

    cbz x20, .L_rl_done
    sub x20, x20, #1             // reservar 1 byte para '\0'

.L_rl_loop:
    cmp x21, x20
    bge .L_rl_terminate

    mov x0, #0                   // fd = stdin
    add x1, x19, x21             // &buf[i]
    mov x2, #1                   // leer 1 byte
    mov x8, #63                  // syscall read (ARM64 Linux)
    svc #0

    cmp x0, #0
    ble .L_rl_terminate          // EOF o error

    ldrb w3, [x19, x21]
    cmp w3, #'\n'
    beq .L_rl_terminate

    add x21, x21, #1
    b .L_rl_loop

.L_rl_terminate:
    strb wzr, [x19, x21]         // escribir '\0'
    mov x0, x21                  // retornar longitud

.L_rl_done:
    ldr x21, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #48
    ret


// ------------------------------------------------------------
// print_int: convierte un entero sin signo (x0) a decimal ASCII
//            usando itoa_buffer y lo imprime en stdout.
// Entrada: x0 = entero sin signo (32/64 bits)
// ------------------------------------------------------------
.global print_int
print_int:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]

    adrp x19, itoa_buffer
    add x19, x19, :lo12:itoa_buffer
    add x20, x19, #31            // puntero al final del buffer de 32 bytes
    strb wzr, [x20]              // terminador '\0'

    mov x21, x0                  // valor a convertir
    mov x22, #10                 // base decimal

    cbnz x21, .L_pi_loop
    sub x20, x20, #1
    mov w3, #'0'
    strb w3, [x20]
    b .L_pi_print

.L_pi_loop:
    cbz x21, .L_pi_print
    udiv x0, x21, x22            // cociente = valor / 10
    msub x1, x0, x22, x21        // residuo = valor - (cociente * 10)
    add w1, w1, #'0'             // convertir digito a ASCII
    sub x20, x20, #1
    strb w1, [x20]
    mov x21, x0
    b .L_pi_loop

.L_pi_print:
    mov x0, x20
    bl print_str

    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #48
    ret


// ------------------------------------------------------------
// print_bin8: imprime los 8 bits (b7..b0) de un byte en stdout
// Entrada: w0 = byte (0..255)
// ------------------------------------------------------------
.global print_bin8
print_bin8:
    stp x29, x30, [sp, #-32]!
    mov x29, sp

    sub sp, sp, #16              // 8 bytes de caracteres '0'/'1' (sp alineado a 16)
    mov w1, #0                   // i = 0..7

.L_pb8_loop:
    cmp w1, #8
    bge .L_pb8_write

    mov w2, #7
    sub w2, w2, w1               // posicion de bit: 7 - i
    lsr w3, w0, w2               // desplazar bit a posicion 0
    and w3, w3, #1               // aislar 0 o 1
    add w3, w3, #'0'             // convertir a ASCII '0' o '1'
    strb w3, [sp, x1]            // guardar en buffer de stack

    add w1, w1, #1
    b .L_pb8_loop

.L_pb8_write:
    mov x0, #1                   // fd = stdout
    mov x1, sp                   // buf = 8 bytes ASCII
    mov x2, #8                   // longitud = 8
    mov x8, #64                  // syscall write (ARM64 Linux)
    svc #0

    add sp, sp, #16
    ldp x29, x30, [sp], #32
    ret