#!/usr/bin/env python3
"""sxb_carga.py : carga un programa .bin en la RAM de la W65C816SXB y lo ejecuta,
sin WDC Tools. Habla con el monitor de WDC (WDCMON) que trae la tarjeta en su
Flash, por el conector USB de la propia tarjeta (FT245, aparece como puerto COM).

Protocolo (WDCMON User Manual y el Uploader de A. Jacobs, dev65):
  la PC envia 55 AA, el monitor responde CC y luego espera un comando:
  2 = escribir memoria: direccion (3 bytes, LSB primero), longitud (2 bytes), datos
  3 = leer memoria:     direccion (3 bytes), longitud (2 bytes) -> datos
  4 = informacion:      -> 29 bytes (byte 3: 0 = 65C02, 1 = 65C816; byte 4: 'X' = SXB)
  5 = ejecutar:         usa la imagen de registros de 16 bytes en $7E00

Uso (con pyserial instalado):
  Mac:      python3 sxb_carga.py --lista
            python3 sxb_carga.py /dev/cu.usbserial-XXXX basic_sxb.bin --dir 0800 --enviar cuadratica.bas --terminal
  Windows:  py sxb_carga.py COM5 hola_usb.bin --terminal

  --dir hhhh       direccion de carga y de arranque (hex), 2000 por omision
  --enviar a.bas   despues de arrancar, teclea el archivo linea por linea
  --terminal       se queda como terminal en el mismo puerto (Ctrl-] para salir)
"""
import argparse
import sys
import time

try:
    import serial
    import serial.tools.list_ports
except ImportError:
    sys.exit("Falta pyserial. Instalalo con:  py -m pip install pyserial")

REGISTROS = 0x7E00


class SXB:
    def __init__(self, puerto, reiniciar=True):
        self.s = serial.Serial(puerto, 115200, bytesize=8, parity='N', stopbits=1,
                               timeout=1.0, rtscts=True)
        if reiniciar:                      # pulso en DTR, como el Uploader de WDC
            for nivel in (True, False, True):
                self.s.dtr = nivel
                time.sleep(0.3)
        self.s.reset_input_buffer()

    def sincroniza(self):
        self.s.write(b'\x55\xAA')
        r = self.s.read(1)
        if r != b'\xCC':
            raise RuntimeError("La SXB no responde (recibi %r). Presiona RESET en la tarjeta "
                               "y revisa que el puerto sea el del USB de la SXB." % r)

    def info(self):
        self.sincroniza()
        self.s.write(b'\x04')
        d = self.s.read(29)
        if len(d) < 5:
            raise RuntimeError("Respuesta incompleta al pedir la informacion de la tarjeta.")
        return d

    def escribe(self, dir_, datos):
        for i in range(0, len(datos), 256):          # bloques de 256 bytes
            trozo = datos[i:i + 256]
            a = dir_ + i
            self.sincroniza()
            self.s.write(bytes([2, a & 0xFF, (a >> 8) & 0xFF, (a >> 16) & 0xFF,
                                len(trozo) & 0xFF, len(trozo) >> 8]) + trozo)
            self.s.flush()

    def lee(self, dir_, n):
        self.sincroniza()
        self.s.write(bytes([3, dir_ & 0xFF, (dir_ >> 8) & 0xFF, (dir_ >> 16) & 0xFF,
                            n & 0xFF, n >> 8]))
        return self.s.read(n)

    def ejecuta(self, dir_):
        img = bytes([0, 0,                      # A
                     0, 0,                      # X
                     0, 0,                      # Y
                     dir_ & 0xFF, (dir_ >> 8) & 0xFF,   # PC
                     0, 0,                      # DP
                     0xFF, 0x00,                # SP
                     0x34,                      # P (I = 1)
                     1,                         # modo emulacion (65C02)
                     0, 0])                     # PBR, DBR
        self.escribe(REGISTROS, img)
        self.sincroniza()
        self.s.write(b'\x05')
        self.s.flush()


def main():
    ap = argparse.ArgumentParser(description="Carga y ejecuta un .bin en la W65C816SXB")
    ap.add_argument('puerto', nargs='?', help="puerto COM del USB de la SXB, p. ej. COM5")
    ap.add_argument('archivo', nargs='?', help="programa binario, p. ej. hola_sxb.bin")
    ap.add_argument('--dir', default='2000', help="direccion de carga en hex (2000)")
    ap.add_argument('--sin-ejecutar', action='store_true', help="solo carga y verifica")
    ap.add_argument('--sin-reset', action='store_true', help="no da el pulso en DTR")
    ap.add_argument('--lista', action='store_true', help="muestra los puertos COM")
    ap.add_argument('--enviar', help="archivo de texto que se teclea despues de arrancar")
    ap.add_argument('--terminal', action='store_true', help="queda como terminal (Ctrl-] sale)")
    a = ap.parse_args()

    if a.lista or not a.puerto:
        for p in serial.tools.list_ports.comports():
            print(f"{p.device:8s} {p.description}")
        if not a.puerto:
            print("\nUso: py sxb_carga.py COMx archivo.bin")
        return

    datos = open(a.archivo, 'rb').read()
    dir_ = int(a.dir, 16)
    t = SXB(a.puerto, reiniciar=not a.sin_reset)

    d = t.info()
    cpu = {0: "W65C02", 1: "W65C816"}.get(d[3], "desconocido (%02X)" % d[3])
    print(f"Tarjeta encontrada: CPU {cpu}, SXB = {'si' if d[4] == ord('X') else 'no'}")

    t.escribe(dir_, datos)
    if t.lee(dir_, len(datos)) != datos:
        sys.exit("La verificacion fallo: lo leido no coincide con lo escrito.")
    print(f"Cargados y verificados {len(datos)} bytes en ${dir_:04X}")

    if a.sin_ejecutar:
        return
    t.ejecuta(dir_)
    print(f"Ejecutando desde ${dir_:04X}.")
    s = t.s
    time.sleep(0.5)
    muestra(s)
    if a.enviar:
        texto = open(a.enviar, 'rb').read().replace(b'\r\n', b'\n').replace(b'\r', b'\n')
        for linea in texto.split(b'\n'):
            if not linea.strip():
                continue
            s.write(linea + b'\r')
            s.flush()
            time.sleep(0.05)
            muestra(s)
        time.sleep(0.3)
        muestra(s)
    if a.terminal:
        terminal(s)


def muestra(s):
    n = s.in_waiting
    if n:
        sys.stdout.write(s.read(n).decode('latin1').replace('\r', ''))
        sys.stdout.flush()


def terminal(s):
    from serial.tools.miniterm import Miniterm
    s.timeout = 0.1
    print("--- terminal en %s (Ctrl-] para salir) ---" % s.port)
    mt = Miniterm(s, echo=False, eol='cr')
    mt.exit_character = chr(0x1D)
    mt.set_rx_encoding('latin1')
    mt.set_tx_encoding('latin1')
    mt.start()
    try:
        mt.join(True)
    except KeyboardInterrupt:
        pass
    mt.join()
    mt.close()


if __name__ == '__main__':
    try:
        main()
    except (RuntimeError, serial.SerialException) as e:
        sys.exit("Error: %s" % e)
