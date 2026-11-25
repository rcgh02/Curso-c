# distutils: language = c++
# cython: language_level = 3

from libcpp.string cimport string
from libcpp.unordered_map cimport unordered_map
from libc.stdio cimport FILE, fopen, fwrite, fread, fclose, fputc, fgetc, EOF

cdef extern from *:
    """
    #include <queue>
    #include <vector>

    struct MinNode {
        char caracter;
        unsigned int frecuencia;
        MinNode *izquierda, *derecha;

        MinNode(char c, unsigned int f) : caracter(c), frecuencia(f), izquierda(nullptr), derecha(nullptr) {}
        ~MinNode() {
            delete izquierda;
            delete derecha;
        }
    };

    struct Comparar {
        bool operator()(MinNode* l, MinNode* r) {
            return l->frecuencia > r->frecuencia;
        }
    };

    typedef std::priority_queue<MinNode*, std::vector<MinNode*>, Comparar> HuffmanMinHeap;
    """
    cdef cppclass MinNode:
        char caracter
        unsigned int frecuencia
        MinNode *izquierda
        MinNode *derecha
        MinNode(char c, unsigned int f)

    cdef cppclass HuffmanMinHeap:
        HuffmanMinHeap()
        void push(MinNode*)
        void pop()
        MinNode* top()
        size_t size()



# Función para generar los códigos de Huffman a partir del árbol
cdef void generar_codigos(MinNode* raiz, string str_actual, unordered_map[char, string]& codigos):
    if raiz == NULL:
        return

    if raiz.caracter != 0: # '\0'
        codigos[raiz.caracter] = str_actual

    generar_codigos(raiz.izquierda, str_actual + b"0", codigos)
    generar_codigos(raiz.derecha, str_actual + b"1", codigos)

cdef void serializar_arbol(MinNode* raiz, FILE* archivo):
    if raiz == NULL:
        return

    if raiz.izquierda == NULL and raiz.derecha == NULL:
        fputc(b'1', archivo)
        fputc(raiz.caracter, archivo)
    else:
        fputc(b'0', archivo)
        serializar_arbol(raiz.izquierda, archivo)
        serializar_arbol(raiz.derecha, archivo)


cdef MinNode* deserializar_arbol(FILE* archivo):
    cdef int token = fgetc(archivo)
    if token == EOF:
        return NULL

    cdef int caracter
    cdef MinNode* nodo_interno

    if token == ord('1'):
        caracter = fgetc(archivo)
        return new MinNode(<char>caracter, 0)
    else:
        nodo_interno = new MinNode(0, 0)
        nodo_interno.izquierda = deserializar_arbol(archivo)
        nodo_interno.derecha = deserializar_arbol(archivo)
        return nodo_interno

cdef void guardar_texto(string texto, unordered_map[char, string]& codigos, MinNode* raiz):
    cdef string str_codificado = b""
    cdef char c
    for c in texto:
        str_codificado += codigos[c]

    cdef FILE* archivo = fopen("Archivo_codificado.bin", "wb")
    if archivo == NULL:
        print("Error al abrir archivo para escritura.")
        return

    serializar_arbol(raiz, archivo)
    fputc(b'\n', archivo)

    cdef int total_bits = str_codificado.length()
    fwrite(&total_bits, sizeof(int), 1, archivo)

    cdef unsigned char byte_actual = 0
    cdef int contador_bits = 0
    cdef char bit

    for bit in str_codificado:
        byte_actual <<= 1
        if bit == ord('1'):
            byte_actual |= 1
        contador_bits += 1

        if contador_bits == 8:
            fputc(byte_actual, archivo)
            byte_actual = 0
            contador_bits = 0

    if contador_bits > 0:
        byte_actual <<= (8 - contador_bits)
        fputc(byte_actual, archivo)

    fclose(archivo)
    print("Guardando archivo extensión .bin .")



cpdef void codificar_huffman(str texto_py):
    cdef string texto = texto_py.encode('utf-8')
    cdef unordered_map[char, unsigned int] frecuencia_mapa
    #cdef char c

    for c in texto:
        frecuencia_mapa[c] += 1

    # Nota: Cython requiere declarar el priority_queue con sus 3 parámetros plantilla
    cdef HuffmanMinHeap min_heap

    cdef char clave_char
    cdef unsigned int freq_val
    for clave_char, freq_val in frecuencia_mapa:
        min_heap.push(new MinNode(clave_char, freq_val))

    cdef MinNode *izq
    cdef MinNode *der
    cdef MinNode *sum_node

    while min_heap.size() != 1:
        izq = min_heap.top()
        min_heap.pop()

        der = min_heap.top()
        min_heap.pop()

        sum_node = new MinNode(0, izq.frecuencia + der.frecuencia)
        sum_node.izquierda = izq
        sum_node.derecha = der
        min_heap.push(sum_node)

    cdef MinNode* raiz = min_heap.top()
    cdef unordered_map[char, string] codigos_huffman
    generar_codigos(raiz, b"", codigos_huffman)

    cdef string codigo_str
    print("=== TABLA DE CODIGOS DE HUFFMAN ===")
    for clave_char, codigo_str in codigos_huffman:
        print(f"{chr(clave_char)} : {codigo_str.decode('utf-8')}")
    guardar_texto(texto, codigos_huffman, raiz)
    del raiz

cpdef void decodificar_huffman():
    cdef FILE* archivo = fopen("Archivo_codificado.bin", "rb")
    if archivo == NULL:
        print("No se pudo abrir el archivo")
        return

    cdef MinNode* raiz_reconstruida = deserializar_arbol(archivo)
    fgetc(archivo) # Leer salto de línea '\n'

    cdef int total_bits = 0
    fread(&total_bits, sizeof(int), 1, archivo)

    cdef string texto_codificado = b""
    cdef int byte_leido
    cdef int bits_leidos = 0
    cdef int i, bit

    while bits_leidos < total_bits:
        byte_leido = fgetc(archivo)
        if byte_leido == EOF:
            break
        for i in range(7, -1, -1):
            if bits_leidos >= total_bits:
                break
            bit = (byte_leido >> i) & 1
            if bit == 1:
                texto_codificado.push_back(ord('1'))
            else:
                texto_codificado.push_back(ord('0'))
            bits_leidos += 1

    fclose(archivo)

    cdef string texto_original = b""
    cdef MinNode* actual = raiz_reconstruida
    cdef char b_char

    for b_char in texto_codificado:
        if b_char == ord('0'):
            actual = actual.izquierda
        else:
            actual = actual.derecha

        if actual.izquierda == NULL and actual.derecha == NULL:
            texto_original += actual.caracter
            actual = raiz_reconstruida

    with open("Archivo_decodificado.txt", "w", encoding="utf-8") as f_out:
        f_out.write(texto_original.decode('utf-8'))

    print("Archivo decodificado guardado exitosamente.")
    del raiz_reconstruida