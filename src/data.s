.section .data

// --- Mensajes de validacion y carga BMP ---
.global msg_err_size
msg_err_size: .asciz "Error: El archivo es demasiado grande o esta vacio.\n"

.global msg_err_bm
msg_err_bm: .asciz "Error: El archivo no tiene firma BMP valida ('BM').\n"

.global msg_err_bpp
msg_err_bpp: .asciz "Error: La imagen debe ser de 24 bits por pixel.\n"

.global msg_err_comp
msg_err_comp: .asciz "Error: La imagen BMP no debe tener compresion.\n"

.global msg_err_dim
msg_err_dim: .asciz "Error: Ancho y alto deben ser mayores que 0.\n"

.global msg_err_offset
msg_err_offset: .asciz "Error: Offset de pixeles invalido en la cabecera BMP.\n"

.global msg_bmp_ok
msg_bmp_ok: .asciz "Imagen BMP cargada y validada correctamente.\n"

// --- Mensajes de filtros y depuracion del primer pixel ---
.global msg_hdr_sepia
msg_hdr_sepia: .asciz "\n--- Calculo primer pixel (SEPIA) ---\n"

.global msg_hdr_gray
msg_hdr_gray: .asciz "\n--- Calculo primer pixel (ESCALA DE GRISES) ---\n"

.global msg_hdr_neg
msg_hdr_neg: .asciz "\n--- Calculo primer pixel (NEGATIVO) ---\n"

.global msg_rgb_init
msg_rgb_init: .asciz "Pixel inicial (R, G, B): ("

.global msg_comma
msg_comma: .asciz ", "

.global msg_close_paren
msg_close_paren: .asciz ")\n"

.global msg_dot_r
msg_dot_r: .asciz "R': S = "

.global msg_dot_g
msg_dot_g: .asciz "G': S = "

.global msg_dot_b
msg_dot_b: .asciz "B': S = "

.global msg_step_round
msg_step_round: .asciz " | +512 = "

.global msg_step_shift
msg_step_shift: .asciz " | >>10 = "

.global msg_step_clamp
msg_step_clamp: .asciz " | Saturado = "

.global msg_rgb_final
msg_rgb_final: .asciz "Pixel final (R', G', B'): ("

.global msg_filter_ok
msg_filter_ok: .asciz "Filtro aplicado y guardado en: "

.global msg_filter_err
msg_filter_err: .asciz "Error: No se pudo guardar la imagen filtrada.\n"

.global out_sepia
out_sepia: .asciz "salida_sepia.bmp"

.global out_gray
out_gray: .asciz "salida_grises.bmp"

.global out_neg
out_neg: .asciz "salida_negativo.bmp"

// --- Mensajes de esteganografia LSB ---
.global msg_prompt_secret
msg_prompt_secret: .asciz "\nIngrese el mensaje ASCII a ocultar (max 100 caracteres): "

.global msg_err_capacity
msg_err_capacity: .asciz "Error: La imagen no tiene capacidad suficiente para ocultar este mensaje.\n"

.global msg_hide_ok
msg_hide_ok: .asciz "Mensaje ocultado correctamente y guardado en: "

.global msg_hide_err
msg_hide_err: .asciz "Error: No se pudo guardar la imagen con el mensaje oculto.\n"

.global msg_extract_hdr
msg_extract_hdr: .asciz "\nMensaje extraido de la imagen: "

.global msg_err_no_msg
msg_err_no_msg: .asciz "\nError: No se encontro un mensaje valido (limite de 100 caracteres sin byte nulo).\n"

.global out_stego
out_stego: .asciz "salida_estego.bmp"

// Datos para imprimir los bits de la segunda letra
.global msg_stego_hdr2
msg_stego_hdr2: .asciz "\n--- Ocultacion bit a bit (2da letra) ---\n"

.global msg_stego_bit
msg_stego_bit: .asciz "Bit "

.global msg_stego_val
msg_stego_val: .asciz " -> byte orig: "

.global msg_stego_new
msg_stego_new: .asciz " | nuevo: "

.global msg_stego_hdr2_pre
msg_stego_hdr2_pre: .asciz "\nSegunda letra: '"

.global msg_stego_hdr2_mid
msg_stego_hdr2_mid: .asciz "' > "

.global msg_stego_arrow
msg_stego_arrow: .asciz " > "

.global msg_stego_sep
msg_stego_sep: .asciz "-----------------\n"

// --- Menu y mensajes generales ---
.global msg_prompt_path
msg_prompt_path: .asciz "\nIngrese la ruta absoluta de la imagen BMP: "

.global msg_menu
msg_menu:
    .ascii "\n==== MENU PRINCIPAL ====\n"
    .ascii "1. Aplicar filtro sepia\n"
    .ascii "2. Aplicar escala de grises\n"
    .ascii "3. Aplicar negativo fotografico\n"
    .ascii "4. Ocultar mensaje en la imagen\n"
    .ascii "5. Extraer mensaje de la imagen\n"
    .ascii "6. Salir\n"
    .ascii "========================\n"
    .asciz "Seleccione una opcion: "

.global msg_err_path
msg_err_path: .asciz "Error: Debe ingresar una ruta absoluta (debe iniciar con '/').\n"

.global msg_err_open
msg_err_open: .asciz "Error: No se pudo abrir el archivo. Verifique que exista.\n"

.global msg_err_opt
msg_err_opt: .asciz "Error: Opcion invalida.\n"

.global msg_bye
msg_bye: .asciz "Saliendo del programa...\n"

.global msg_newline
msg_newline: .asciz "\n"


.section .bss

// --- Entrada y utilidades ---
.align 4
.global input_path
input_path: .skip 512            // Ruta absoluta del archivo

.align 4
.global input_option
input_option: .skip 16           // Opcion del menu

.align 4
.global itoa_buffer
itoa_buffer: .skip 32            // Buffer temporal para convertir enteros a texto

// --- Metadatos BMP ---
.align 4
.global bmp_file_size
bmp_file_size: .skip 8           // Tamano total del archivo leido (en bytes)

.align 4
.global bmp_pixel_offset
bmp_pixel_offset: .skip 4        // Offset donde inicia la matriz de pixeles (ej. 54)

.align 4
.global bmp_width
bmp_width: .skip 4               // Ancho en pixeles (sin signo)

.align 4
.global bmp_height
bmp_height: .skip 4              // Alto absoluto en pixeles (sin signo)

.align 4
.global bmp_stride
bmp_stride: .skip 4              // Bytes totales por fila (multiplo de 4)

.align 4
.global bmp_padding
bmp_padding: .skip 4             // Bytes de relleno por fila (0, 1, 2 o 3)

// --- Esteganografia ---
.align 4
.global stego_msg_buf
stego_msg_buf: .skip 128         // Buffer para leer o reconstruir el mensaje ASCII

// --- Buffer principal de imagen ---
.align 4
.global bmp_buffer
bmp_buffer: .skip 16777216       // 16 MB para la imagen BMP en memoria