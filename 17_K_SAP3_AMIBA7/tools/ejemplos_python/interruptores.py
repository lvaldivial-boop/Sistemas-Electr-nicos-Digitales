# Lee los interruptores, cuenta los unos y muestra el valor invertido
x = sw()
unos = 0
for i in range(8):
    if x & (1 << 0):
        unos += 1
    x = x >> 1
print("Interruptores en 1:", unos)
out(~sw())
