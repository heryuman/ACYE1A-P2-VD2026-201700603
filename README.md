# Editor de Imágenes BMP y Esteganografía en ARM64

**Curso:** Arquitectura de Computadores y Ensambladores 1  
**Universidad:** Universidad de San Carlos de Guatemala  
**Repositorio:** `ACYE1A-P2-VD2026-201700603`  
**Entorno de ejecución:** Linux AArch64 emulado con `qemu-aarch64` en Arch Linux


- **Parte I — Manual de Usuario:** instalación, compilación, uso del menú, archivos de salida, orden recomendado y resolución de errores comunes.
- **Parte II — Manual Técnico:** arquitectura modular, diagrama de flujo, estructura y validación del BMP de 24 bits, rutinas principales, fórmulas de punto fijo, esteganografía LSB y verificación numérica.

---

## Índice

- [Parte I: Manual de Usuario](#parte-i-manual-de-usuario)
  - [1. Requisitos e Instalación](#1-requisitos-e-instalación)
  - [2. Compilación y Ejecución](#2-compilación-y-ejecución)
  - [3. Uso del Programa y Menú](#3-uso-del-programa-y-menú)
  - [4. Archivos de Salida y Orden Recomendado](#4-archivos-de-salida-y-orden-recomendado)
  - [5. Errores Comunes y Solución Rápida](#5-errores-comunes-y-solución-rápida)
- [Parte II: Manual Técnico](#parte-ii-manual-técnico)
  - [1. Arquitectura del Programa](#1-arquitectura-del-programa)
  - [2. Flujo General del Programa (Diagrama de Flujo)](#2-flujo-general-del-programa-diagrama-de-flujo)
  - [3. Formato de la Cabecera BMP de 24 Bits](#3-formato-de-la-cabecera-bmp-de-24-bits)
  - [4. Rutinas Principales y Fórmulas de los Filtros](#4-rutinas-principales-y-fórmulas-de-los-filtros)
  - [5. Esteganografía LSB (`stego.s`)](#5-esteganografía-lsb-stegos)
  - [6. Pruebas y Verificación (Entero vs. Punto Flotante)](#6-pruebas-y-verificación-entero-vs-punto-flotante)

---

# Parte I: Manual de Usuario

## 1. Requisitos e Instalación

En **Arch Linux**, instala el ensamblador cruzado, el enlazador y el emulador de usuario AArch64:

```bash
sudo pacman -S aarch64-linux-gnu-binutils qemu-user make
```

La imagen de entrada debe ser un archivo **BMP de 24 bits sin compresión** (`BI_RGB`), con dimensiones mayores que 0 y firma `BM`.

## 2. Compilación y Ejecución

```bash
# Compilar (los objetos y binarios se generan en out/)
make

# Ejecutar el programa bajo QEMU AArch64
make run

# Limpiar artefactos compilados
make clean
```

## 3. Uso del Programa y Menú

1. Al iniciar, ingresa la **ruta absoluta** del archivo BMP de entrada (debe iniciar con `/`, por ejemplo `/home/usuario/imagenes/Ejemplo1.bmp`).
2. Una vez validada la cabecera, selecciona una opción del menú:

| Opción | Acción | Archivo de salida |
| :---: | :--- | :--- |
| `1` | Aplicar filtro sepia | `salida_sepia.bmp` |
| `2` | Aplicar escala de grises | `salida_grises.bmp` |
| `3` | Aplicar negativo fotográfico | `salida_negativo.bmp` |
| `4` | Ocultar mensaje ASCII (LSB) | `salida_estego.bmp` |
| `5` | Extraer mensaje oculto (LSB) | Impresión en consola |
| `6` | Salir del programa | — |

## 4. Archivos de Salida y Orden Recomendado

- El archivo BMP original **no se modifica**.
- Si deseas combinar un filtro con esteganografía, **aplica primero el filtro** (opciones `1`, `2` o `3`) y **al final oculta el mensaje** (opción `4`), ya que recalcular los colores sobrescribe los bits LSB.
- En las operaciones de filtros se muestra en consola el cálculo paso a paso del primer píxel; en la opción `4` se muestra el detalle bit a bit de la segunda letra.

## 5. Errores Comunes y Solución Rápida

- **Ruta relativa:** si escribes `imagen.bmp`, el programa rechaza la entrada y pide nuevamente la ruta absoluta.
- **Cabecera inválida:** verifica que el archivo exista, tenga firma `BM`, sea de 24 bits y no use compresión.
- **Capacidad insuficiente:** reduce la longitud del mensaje o usa una imagen con mayor área en píxeles.
- **Sin mensaje válido al extraer:** ocurre si la imagen no contiene un terminador nulo (`0x00`) dentro del límite configurado de extracción.

---

# Parte II: Manual Técnico

## 1. Arquitectura del Programa

El proyecto está implementado íntegramente en lenguaje ensamblador **ARM64 (AArch64)**, sin librerías estándar de C (`printf`, `malloc`, `fopen`, etc.) y sin instrucciones de punto flotante ni NEON/SIMD. Toda la interacción con el sistema operativo se realiza mediante llamadas al sistema (*syscalls*) de Linux y se respeta estrictamente la convención de llamadas **AAPCS64** (argumentos en `x0–x7`, retorno en `x0`, preservación de `x19–x28`, `x29` y `x30` en el *stack*).

### Organización Modular

| Archivo | Responsabilidad |
| :--- | :--- |
| `Makefile` | Automatiza el ensamblado (`aarch64-linux-gnu-as`), enlazado (`aarch64-linux-gnu-ld`) y ejecución en QEMU, colocando los binarios en `out/`. |
| `main.s` | Punto de entrada (`_start`), lectura/validación inicial de ruta absoluta y bucle del menú principal. |
| `data.s` | Declaración de cadenas, mensajes de error y búferes en `.bss` (`bmp_buffer` de 16 MB, `stego_msg_buf`, metadatos BMP). |
| `utils.s` | Rutinas reutilizables de E/S por *syscalls* (`strlen`, `print_str`, `read_line`, `print_int`, `print_bin8`). |
| `bmp.s` | Apertura (`openat`), lectura (`read`), cierre (`close`), validación de cabecera BMP, cálculo de `stride`/`padding` y escritura (`bmp_save_file`). |
| `filters.s` | Implementación de los filtros **Sepia**, **Escala de Grises** y **Negativo Fotográfico**, incluyendo la impresión paso a paso del primer píxel. |
| `stego.s` | Codificación (`hide_message`) y decodificación (`extract_message`) por esteganografía LSB respetando el *padding* por fila. |

---

## 2. Flujo General del Programa (Diagrama de Flujo)

![Diagrama de flujo del programa](img2/Diagrama-flujo.png)

---

## 3. Formato de la Cabecera BMP de 24 Bits

El programa lee y valida la cabecera BMP en formato **Little-Endian** (`ldrh` para 16 bits, `ldr wN` para 32 bits):

| Campo | Offset | Tamaño | Validación aplicada |
| :--- | :--- | :--- | :--- |
| Firma | `0x00` | 2 bytes | Debe ser `"BM"` (`0x4D42` en Little-Endian). |
| Offset de píxeles | `0x0A` | 4 bytes | Debe ser $\ge 54$ y menor que el tamaño total del archivo. |
| Ancho | `0x12` | 4 bytes | Debe ser $> 0$. |
| Alto | `0x16` | 4 bytes | Debe ser $\ne 0$ (si es negativo se usa su valor absoluto). |
| Bits por píxel | `0x1C` | 2 bytes | Debe ser exactamente `24`. |
| Compresión | `0x1E` | 4 bytes | Debe ser `0` (`BI_RGB`, sin compresión). |

### Cálculo de *Stride* y *Padding*

Cada fila de un BMP de 24 bits debe ocupar un múltiplo de 4 bytes:

$$\text{stride} = 4 \cdot \left\lfloor \frac{\text{ancho} \times 3 + 3}{4} \right\rfloor$$

$$\text{padding} = \text{stride} - (\text{ancho} \times 3)$$

En ARM64 se evita la división entera aplicando una máscara AND:

```armasm
mul w4, w1, w3      // ancho * 3
add w5, w4, #3      // (ancho * 3) + 3
and w5, w5, #-4     // stride (múltiplo de 4)
sub w6, w5, w4      // padding (0, 1, 2 o 3 bytes)
```

Los píxeles en la matriz se almacenan en orden **B, G, R**.

---

## 4. Rutinas Principales y Fórmulas de los Filtros

Para evitar punto flotante, los filtros lineales escalan los coeficientes por $1024 = 2^{10}$, suman $512$ para redondear al entero más cercano, dividen mediante corrimiento lógico a la derecha (`lsr #10`) y saturan al rango $[0, 255]$.

### 4.1 Filtro Sepia (`apply_sepia` en `filters.s`)

$$R' = \min\Big(255,\ (402 \cdot R + 787 \cdot G + 194 \cdot B + 512) \gg 10\Big)$$
$$G' = \min\Big(255,\ (357 \cdot R + 702 \cdot G + 172 \cdot B + 512) \gg 10\Big)$$
$$B' = \min\Big(255,\ (279 \cdot R + 547 \cdot G + 134 \cdot B + 512) \gg 10\Big)$$

Guarda el resultado en `salida_sepia.bmp` e imprime en consola el desglose completo del primer píxel.

### 4.2 Escala de Grises (`apply_grayscale` en `filters.s`)

$$Y = (306 \cdot R + 601 \cdot G + 117 \cdot B + 512) \gg 10$$

Se asigna $R' = G' = B' = Y$ y se guarda en `salida_grises.bmp`. Como $306 + 601 + 117 = 1024$, el valor nunca excede 255.

### 4.3 Negativo Fotográfico (`apply_negative` en `filters.s`)

Se invierte cada canal usando XOR con `0xFF` (complemento a uno):

$$R' = R \oplus \text{0xFF}, \quad G' = G \oplus \text{0xFF}, \quad B' = B \oplus \text{0xFF}$$

Se guarda en `salida_negativo.bmp`.

---

## 5. Esteganografía LSB (`stego.s`)

### 5.1 Ocultación (`hide_message`)
1. Lee el mensaje ASCII por teclado y limpia saltos de línea/retorno de carro residuales antes del terminador nulo (`0x00`).
2. Verifica que haya espacio suficiente considerando el *stride* y el alto de la imagen (incluyendo el byte nulo final):
   $$(\text{longitud} + 1) \times 8 \le \text{stride} \times \text{alto} \times 8$$
3. Para cada carácter (incluyendo el byte nulo `0x00` final), extrae cada bit del bit 0 al bit 7, limpia el LSB del siguiente byte de color (`AND 0xFE`) e inserta el bit (`OR bit`).
4. Salta los bytes de `padding` al completar cada fila (`ancho * 3` bytes útiles).
5. Guarda la imagen resultante en `salida_estego.bmp`.

### 5.2 Extracción (`extract_message`)
1. Recorre los bytes de color de la imagen exactamente igual que en `hide_message` (saltando `padding`).
2. Lee bloques de 8 bytes, aísla el bit 0 con `AND 0x01`, lo desplaza con `LSL` y lo une con `OR` para reconstruir el byte ASCII.
3. Si el byte reconstruido es `0x00`, detiene la lectura e imprime el mensaje.
4. Si tras **100 caracteres** no aparece el byte nulo en la ranura siguiente, informa que no existe un mensaje válido.

---

## 6. Pruebas y Verificación (Entero vs. Punto Flotante)

### Comparación numérica para un píxel de referencia $(R=200, G=150, B=100)$

| Filtro / Canal | Fórmula Punto Flotante | Resultado Flotante (redondeado) | Fórmula Entera ARM64 ($\times 1024$) | Resultado Entero | Diferencia |
| :--- | :--- | :---: | :--- | :---: | :---: |
| Sepia $R'$ | $0.393(200)+0.769(150)+0.189(100)$ | $212.85 \approx 213$ | $(402\cdot 200+787\cdot 150+194\cdot 100+512)\gg 10$ | $213$ | $0$ |
| Sepia $G'$ | $0.349(200)+0.686(150)+0.168(100)$ | $189.50 \approx 190$ | $(357\cdot 200+702\cdot 150+172\cdot 100+512)\gg 10$ | $190$ | $0$ |
| Sepia $B'$ | $0.272(200)+0.534(150)+0.131(100)$ | $147.60 \approx 148$ | $(279\cdot 200+547\cdot 150+134\cdot 100+512)\gg 10$ | $148$ | $0$ |
| Grises $Y$ | $0.299(200)+0.587(150)+0.114(100)$ | $159.25 \approx 159$ | $(306\cdot 200+601\cdot 150+117\cdot 100+512)\gg 10$ | $159$ | $0$ |
| Negativo $(R',G',B')$ | $(255-200,\ 255-150,\ 255-100)$ | $(55,\ 105,\ 155)$ | $(200\oplus 255,\ 150\oplus 255,\ 100\oplus 255)$ | $(55,\ 105,\ 155)$ | $0$ |

