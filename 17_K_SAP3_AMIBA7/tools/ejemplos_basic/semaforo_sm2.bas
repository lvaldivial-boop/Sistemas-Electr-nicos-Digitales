10 rem Semaforo SM2 (Apendice G)
20 rem generado por fsm2basic.py
30 k=20000: s=1: t=0
100 if s=1 then goto 1000
110 if s=2 then goto 1100
120 if s=3 then goto 1200
130 if s=4 then goto 1300
140 if s=5 then goto 1400
150 if s=6 then goto 1500
800 gosub 900
810 t=t+1
820 goto 100
900 d=0
910 d=d+1: rpt d<k
920 return
1000 rem estado1
1010 if t=4 then s=2
1020 if s=2 then goto 100
1030 print "t=";t;" estado1 D1=rojo D2=rojo D3=verde"
1040 goto 800
1100 rem estado2
1110 if t=6 then s=3
1120 if s=3 then goto 100
1130 print "t=";t;" estado2 D1=rojo D2=rojo D3=amarillo"
1140 goto 800
1200 rem estado3
1210 if t=11 then s=4
1220 if s=4 then goto 100
1230 print "t=";t;" estado3 D1=rojo D2=verde D3=rojo"
1240 goto 800
1300 rem estado4
1310 if t=13 then s=5
1320 if s=5 then goto 100
1330 print "t=";t;" estado4 D1=rojo D2=amarillo D3=rojo"
1340 goto 800
1400 rem estado5
1410 if t=18 then s=6
1420 if s=6 then goto 100
1430 print "t=";t;" estado5 D1=verde D2=rojo D3=rojo"
1440 goto 800
1500 rem estado6
1510 if t=20 then s=1
1520 if s=1 then t=0
1530 if s=1 then goto 100
1540 print "t=";t;" estado6 D1=amarillo D2=rojo D3=rojo"
1550 goto 800
