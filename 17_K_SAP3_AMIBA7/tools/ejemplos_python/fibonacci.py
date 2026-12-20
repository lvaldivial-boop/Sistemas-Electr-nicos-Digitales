# Serie de Fibonacci hasta 10000; el ultimo valor sale tambien en los LEDs
a = 0
b = 1
while a < 10000:
    print(a)
    a, b = b, a + b
out(a)
