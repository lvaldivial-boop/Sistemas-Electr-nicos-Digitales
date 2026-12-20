# Numeros primos menores que 60 (divisiones con %)
print("Primos:")
n = 2
cuenta = 0
while n < 60:
    d = 2
    es_primo = True
    while d * d <= n:
        if n % d == 0:
            es_primo = False
            break
        d += 1
    if es_primo:
        print(n, end=" ")
        cuenta += 1
    n += 1
print()
print("Total:", cuenta)
out(cuenta)
