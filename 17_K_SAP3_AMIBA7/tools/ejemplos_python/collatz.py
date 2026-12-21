# Conjetura de Collatz para 27: cuantos pasos y cual es el valor mas alto
def collatz(n):
    global mayor
    pasos = 0
    mayor = n
    while n != 1:
        if n % 2 == 0:
            n = n // 2
        else:
            n = 3 * n + 1
        if n > mayor:
            mayor = n
        pasos += 1
    return pasos

mayor = 0
p = collatz(27)
print("27 llega a 1 en", p, "pasos; maximo", mayor)
out(p)
