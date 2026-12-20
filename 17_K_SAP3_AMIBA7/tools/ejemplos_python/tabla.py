# Tabla de multiplicar con for anidados, break y continue
for i in range(1, 6):
    for j in range(1, 10):
        if j == 4:
            continue
        if i * j > 30:
            break
        print(i * j, end=" ")
    print()
for k in range(5, 0, -1):
    print(k, end=" ")
print("despegue")
