.section .text
.global _start
//.global _mainp2   // para llamada en C
_start:
//_mainp2:
    // Pedir ruta absoluta
    adrp x0, msg_prompt_path
    add x0, x0, :lo12:msg_prompt_path
    bl print_str

    adrp x0, input_path
    add x0, x0, :lo12:input_path
    mov x1, #512
    bl read_line

    // Validar que inicie con '/' (ruta absoluta)
    adrp x0, input_path
    add x0, x0, :lo12:input_path
    ldrb w1, [x0]
    cmp w1, #'/'
    bne err_invalid_path

    // Cargar y validar la cabecera BMP
    bl bmp_load_and_validate
    cmp x0, #0                   //  si retronó 0 es exito
    bne _start                   // si retornó -1 (error), volver a pedir la ruta
   // bne _mainp2     // para llamada en C

menu_loop:
    adrp x0, msg_menu
    add x0, x0, :lo12:msg_menu
    bl print_str

    adrp x0, input_option
    add x0, x0, :lo12:input_option
    mov x1, #16
    bl read_line

    adrp x0, input_option
    add x0, x0, :lo12:input_option
    ldrb w1, [x0]

    cmp w1, #'1'
    beq opt_sepia
    cmp w1, #'2'
    beq opt_gray
    cmp w1, #'3'
    beq opt_neg
    cmp w1, #'4'
    beq opt_hide
    cmp w1, #'5'
    beq opt_extract
    cmp w1, #'6'
    beq exit_prog

    adrp x0, msg_err_opt
    add x0, x0, :lo12:msg_err_opt
    bl print_str
    b menu_loop

opt_sepia:
    adrp x0, input_path
    add x0, x0, :lo12:input_path
    bl bmp_load_and_validate
    bl apply_sepia
    b menu_loop

opt_gray:
    adrp x0, input_path
    add x0, x0, :lo12:input_path
    bl bmp_load_and_validate
    bl apply_grayscale
    b menu_loop

opt_neg:
    adrp x0, input_path
    add x0, x0, :lo12:input_path
    bl bmp_load_and_validate
    bl apply_negative
    b menu_loop

opt_hide:
    adrp x0, input_path
    add x0, x0, :lo12:input_path
    bl bmp_load_and_validate
    bl hide_message
    b menu_loop

opt_extract:
    adrp x0, input_path
    add x0, x0, :lo12:input_path
    bl bmp_load_and_validate
    bl extract_message
    b menu_loop

err_invalid_path:
    adrp x0, msg_err_path
    add x0, x0, :lo12:msg_err_path
    bl print_str
    b _start
    //b _mainp2 // para llamada en C

exit_prog:
    adrp x0, msg_bye
    add x0, x0, :lo12:msg_bye
    bl print_str

    mov x0, #0                  // codigo de retorno 0
    mov x8, #93                 // syscall exit
    svc #0