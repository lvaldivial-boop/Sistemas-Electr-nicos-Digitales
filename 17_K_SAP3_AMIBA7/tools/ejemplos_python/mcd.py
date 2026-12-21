# Maximo comun divisor con una funcion (algoritmo de Euclides)
def mcd(a, b):
    while b != 0:
        r = a % b
        a = b
        b = r
    return a

def mcm(a, b):
    return a // mcd(a, b) * b

print("mcd(1071, 462) =", mcd(1071, 462))
print("mcm(21, 6) =", mcm(21, 6))
out(mcd(1071, 462))
