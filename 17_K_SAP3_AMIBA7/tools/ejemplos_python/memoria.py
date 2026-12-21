# Llena un bloque de memoria, lo copia (como el ejemplo 12-4) y lo suma
for i in range(16):
    mem[0x2000 + i] = i * 3
suma = 0
for i in range(16):
    mem[0x3000 + i] = mem[0x2000 + i]
    suma += mem[0x3000 + i]
print("Suma del bloque copiado:", suma)
out(suma)
