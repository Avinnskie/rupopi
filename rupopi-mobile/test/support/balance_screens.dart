import 'package:sakuflow/src/lib/price_screenshot_parser.dart';

/// Satu screenshot buatan sendiri, beserta teks yang terbaca darinya.
typedef BalanceScreen = ({
  String app,
  String kind,
  bool isDark,
  double? balance,
  String text,
});

/// Hasil membaca 30 screenshot sintetis: gambar pertama sampai ke-30 dari 300
/// gambar ujian, tanpa dipilih. Tidak ada screenshot atau data orang sungguhan.
///
/// Dibaca dengan Tesseract, bukan ML Kit yang dipakai di aplikasinya, jadi
/// angka ketepatannya hanya gambaran. Salah bacanya sengaja dibiarkan.
const balanceScreens = <BalanceScreen>[
  (
    app: 'gopay',
    kind: 'besar',
    isDark: true,
    balance: 42562,
    text: '''
30 26 23.39
30 26 4G 87%
127 33 Halo, Sari
120 48 GoPay
646 26 Tarik Tunai
646 26 Isi Saldo
646 28 ARIS
645 27 Transfer
804 35 Promo cashback hingga Rp100.000
964 33 Transaksi terakhir
1044 40 Pembayaran Kopi Senja
1094 24 28 Des 2026
1064 40 +Rp 8.000
1189 33 Transfer ke Rina
1239 24 22 Des 2026
1209 40 -Rp 6.307.954
''',
  ),
  (
    app: 'mandiri',
    kind: 'besar',
    isDark: false,
    balance: 31000,
    text: '''
33 27 21.52
33 28 4G 87%
129 43 Mandiri
139 36 Halo, Sari
316 37 Saldo Rekening Utama
390 96 Rp 31.000
511 29 1381 3804 70
720 35 Riwayat
719 29 Transfer
721 34 Bayar
720 30 QRIS
891 38 Gratis biaya transfer s/d Rp 1.000.000
1066 36 Transaksi terakhir
1154 35 Transfer masuk Budi
1209 24 5 Des 2026
1176 42 - Rp10.760.738
1313 44 Transfer masuk Warung Ibu
1335 42 -Rp 68.061
1368 24 26 Des 2026
''',
  ),
  (
    app: 'shopeepay',
    kind: 'besar',
    isDark: true,
    balance: 5849,
    text: '''
21 17 aL
21 18 4G 87%
86 34 ShopeePay
91 22 Halo, Sari
468 19 Tarik Tunai
468 19 Isi Saldo
468 19 Pulsa
469 22 Bayar
583 25 Promo cashback hingga Rp50.000
694 23 Transaksi terakhir
748 29 Pembayaran Budi
780 17 19 Des 2026
761 28 -Rp 326.830
846 29 Transfer masuk Kopi Senja
878 17 14 Des 2026
859 28 - Rp2.554.649
''',
  ),
  (
    app: 'seabank',
    kind: 'sembunyi',
    isDark: false,
    balance: 329000,
    text: '''
21 17 08.04
21 17 4G 87%
86 26 SeaBank
91 22 Halo, Sari
209 19 Saldo Tersedia
253 54 Rp ........
423 17 Pulsa
422 23 Tagihan
422 23 Riwayat
423 22 Bayar
537 25 Gratis biaya transfer s/d Rp 1.000.000
648 22 Transaksi terakhir
735 15 18 Des 2026
702 28 Pembayaran Kopi Senja
715 27 +Rp 66.000
801 27 Bayar PLN
833 15 13 Des 2026
813 27 Rp59.784
898 28 Pembayaran Budi
931 15 22 Des 2026
911 27 - Rp35.000
''',
  ),
  (
    app: 'gopay',
    kind: 'besar',
    isDark: false,
    balance: 10169,
    text: '''
21 17 17.33
21 17 AG 87%
86 34 GoPay
88 23 Halo, Sari
207 24 Saldo GoPay
255 63 Rp. 10.169
333 19 5323 7829 69
471 22 Riwayat
471 20 QRIS
470 18 Pulsa
470 18 Tarik Tunai
599 23 Transaksi terakhir
655 30 Pembayaran Warung Ibu
690 16 24 Des 2026
670 28 -Rp6.038
757 30 Transfer ke Kopi Senja
772 28 - Rp5.952.173
792 16 10 Des 2026
859 30 Transfer masuk Kopi Senja
894 16 26 Des 2026
874 28 +Rp70.400
961 30 Transfer masuk Kopi Senja
996 16 14 Des 2026
976 28 +Rp 362.319
''',
  ),
  (
    app: 'bri',
    kind: 'kecil',
    isDark: true,
    balance: 6000,
    text: '''
30 28 08.10
30 28 4G 87%
129 40 BRImo
133 33 Halo, Sari
310 29 Total Saldo
372 58 Rp6.000
588 28 Pulsa
588 35 Tagihan
588 35 Riwayat
589 34 Bayar
782 35 Transaksi terakhir
866 43 Transfer ke Kopi Senja
918 24 2 Des 2026
887 43 -Rp 636.174
1019 43 Bayar Kopi Senja
1071 24 2 Des 2026
1040 43 Rp34.704
1224 24 22 Des 2026
1172 43 Pembayaran PLN
1193 43 - Rp4.000
1325 43 Pembayaran Rina
1377 24 3 Des 2026
1346 43 -Rp3.243
''',
  ),
  (
    app: 'shopeepay',
    kind: 'samping',
    isDark: true,
    balance: 948000,
    text: '''
32 25 12.58
32 25 4G 87%
129 50 ShopeePay
137 33 Halo, Sari
345 42 Saldo ShopeePay
337 57 Rp948.000
446 36 No. Rekening 9540 1205 39
650 32 QRIS
649 27 Isi Saldo
649 26 Transfer
649 27 Tarik Tunai
821 36 Promo cashback hingga Rp25.000
987 34 Transaksi terakhir
1068 43 Bayar Rina
1087 41 -Rp 3.000
1117 23 15 Des 2026
1264 23 19 Des 2026
1215 42 Pembayaran PLN
1234 41 -Rp63.220.892
''',
  ),
  (
    app: 'bca',
    kind: 'besar',
    isDark: false,
    balance: 987704,
    text: '''
28 25 21.01
28 25 46 87%
118 47 myBCA
122 32 Halo, Sari
284 27 Total Balance
344 67 Rp 987.704
431 26 9978 3469 98
619 26 Transfer
620 28 ORIS
619 26 Tarik Tunai
619 26 Pulsa
773 35 Gratis biaya transfer s/d Rp 500.000
932 32 Transaksi terakhir
1009 40 Transfer masuk Kopi Senja
1056 22 17 Des 2026
1029 39 +Rp9.587
1149 40 Bayar Warung Ibu
1196 22 21 Des 2026
1169 39 - Rp2.539
1289 40 Bayar Warung Ibu
1337 22 6 Des 2026
1309 39 - Rp 360
''',
  ),
  (
    app: 'shopeepay',
    kind: 'samping',
    isDark: true,
    balance: 2526626,
    text: '''
33 28 04.30
33 28 4G 87%
131 51 ShopeePay
139 36 Halo, Sari
351 42 Saldo ShopeePay
340 59 IDR 2,526,626.00
451 37 No. Rekening 8148 4304 32
659 29 Transfer
660 35 Riwayat
660 28 Tarik Tunai
660 35 Tagihan
856 36 Transaksi terakhir
945 42 Bayar PLN
999 24 6 Des 2026
966 42 -Rp 41.523
1103 35 Transfer masuk Rina
1158 24 18 Des 2026
1125 42 -Rp 42.833
''',
  ),
  (
    app: 'bca',
    kind: 'besar',
    isDark: true,
    balance: 11328,
    text: '''
27 26 09.33
27 26 4G 87%
117 48 myBCA
121 33 Halo, Sari
628 39 Tarik Tunai
633 31 Bayar
628 40 Isi Saldo
632 30 QRIS
810 33 Transaksi terakhir
887 33 Transfer masuk Budi
934 24 1 Des 2026
907 40 - Rp 28.000
1027 33 Transfer ke PLN
1074 24 11 Des 2026
1047 40 Rp80.558
''',
  ),
  (
    app: 'bca',
    kind: 'besar',
    isDark: false,
    balance: 7058,
    text: '''
30 28 07.04
30 28 4G 87%
128 52 myBCA
132 34 Halo, Sari
309 31 Saldo
377 86 Rp 7.058
484 29 2911 5477 77
690 28 Transfer
689 29 Isi Saldo
690 28 Tarik Tunai
689 29 Pulsa
884 35 Transaksi terakhir
968 43 Pembayaran PLN
989 43 -Rp50.000
1020 24 20 Des 2026
1121 43 Bayar Kopi Senja
1173 24 22 Des 2026
1142 43 Rp 1.282.000
''',
  ),
  (
    app: 'ovo',
    kind: 'poin',
    isDark: true,
    balance: 5694,
    text: '''
29 24 00.03
29 24 4G 87%
119 36 Ovo
125 31 Halo, Sari
676 30 QRIS
676 30 Bayar
675 25 Pulsa
675 25 Tarik Tunai
832 34 Gratis biaya transfer s/d Rp 500.000
985 31 Transaksi terakhir
1104 22 7 Des 2026
1059 39 Bayar Kopi Senja
1077 38 Rp87.676.386
1194 39 Pembayaran Warung Ibu
1239 22 7 Des 2026
1211 38 -Rp 1.000
''',
  ),
  (
    app: 'gopay',
    kind: 'besar',
    isDark: false,
    balance: 6098411,
    text: '''
31 24 04.56
30 26 4G 87%
120 47 GoPay
124 40 Halo, Sari
289 28 Saldo Aktif
351 68 Rp6.098.411
442 26 5109 8757 60
632 26 Transfer
633 31 Bayar
632 32 Riwayat
632 32 Tagihan
812 33 Transaksi terakhir
892 41 Transfer masuk Warung
925 6 -
946 31 Ibu
965 40 Rp5.232.601
996 22 28 Des 2026
1090 33 Transfer masuk PLN
1110 40 +Rp635.186
1141 22 5 Des 2026
1287 22 17 Des 2026
1237 40 Pembayaran Rina
1256 40 -Rp82.847
1382 33 Transfer ke PLN
1433 22 24 Des 2026
1402 40 Rp21.052.685
''',
  ),
  (
    app: 'mandiri',
    kind: 'besar',
    isDark: false,
    balance: 32000,
    text: '''
20 18 12.21
20 19 4G 87%
84 36 Livin' by Mandiri
88 23 Halo, Sari
206 20 Saldo Tersedia
249 40 32.000
313 19 1411 4571 48
450 18 Transfer
450 21 ORIS
450 23 Tagihan
450 18 Isi Saldo
579 24 Transaksi terakhir
635 24 Transfer masuk PLN
670 16 16 Des 2026
650 28 - Rp 55.627
737 29 Bayar Warung Ibu
772 16 26 Des 2026
752 28 Rp3.744.000
''',
  ),
  (
    app: 'gopay',
    kind: 'besar',
    isDark: true,
    balance: 5913000,
    text: '''
30 28 06.40
30 28 4G 87%
132 35 Halo, Sari
128 52 GoPay
674 29 Pulsa
675 32 QRIS
675 35 Bayar
674 36 Tagihan
843 38 Promo cashback hingga Rp25.000
1015 36 Transaksi terakhir
1099 45 Bayar Budi
1151 26 16 Des 2026
1121 44 Rp 670.540
1252 36 Transfer masuk PLN
1304 26 4 Des 2026
1274 44 #Rp241.152
''',
  ),
  (
    app: 'seabank',
    kind: 'samping',
    isDark: false,
    balance: 3124,
    text: '''
30 28 16.35
30 28 4G 87%
127 42 SeaBank
133 33 Halo, Sari
344 35 Total Saldo
337 60 Rp. 3.124
442 37 No. Rekening 3333 5045 62
648 28 Transfer
648 35 Tagihan
649 34 Bayar
648 35 Riwayat
842 35 Transaksi terakhir
926 43 Pembayaran Kopi Senja
948 42 Rp 6.662
978 24 24 Des 2026
1079 43 Bayar Kopi Senja
1131 24 21 Des 2026
1101 42 -Rp6.058.686
1232 43 Bayar Kopi Senja
1284 24 26 Des 2026
1254 42 -Rp 688.000
''',
  ),
  (
    app: 'ovo',
    kind: 'kecil',
    isDark: false,
    balance: 1000,
    text: '''
31 26 19.01
31 27 46 87%
129 40 OVO
133 34 Halo, Sari
310 29 Total Balance
374 55 Rp 1.000,00
588 27 Isi Saldo
588 27 Pulsa
588 27 Transfer
588 35 Tagihan
782 35 Transaksi terakhir
866 35 Transfer ke PLN
888 42 -Rp 84.655
918 24 2 Des 2026
1019 43 Transfer masuk Warung Ibu
1072 23 10 Des 2026
1041 42 - Rp 1.000
1174 42 Bayar Kopi Senja
1224 24 22 Des 2026
1194 42 - Rp9.395
1325 44 Transfer masuk Kopi Senja
1377 24 24 Des 2026
1347 42 - Rp50.711.123
''',
  ),
  (
    app: 'mandiri',
    kind: 'samping',
    isDark: true,
    balance: 520581,
    text: '''
21 17 20.20
21 17 4G 87%
86 26 Mandiri
91 22 Halo, Sari
230 22 Saldo Mandiri
225 38 Rp 520.581
297 24 No. Rekening 8612 5548 71
432 23 Riwayat
432 18 Tarik Tunai
433 22 Bayar
432 18 Isi Saldo
560 22 Transaksi terakhir
615 27 Bayar PLN
647 15 19 Des 2026
627 27 +Rp16.476.471
712 28 Transfer masuk Warung Ibu
725 27 -Rp 446.000
745 15 17 Des 2026
843 15 23 Des 2026
810 28 Pembayaran Warung Ibu
823 27 -Rp4.000
908 28 Transfer masuk Warung Ibu
941 15 8 Des 2026
921 27 Rp54.712
''',
  ),
  (
    app: 'ovo',
    kind: 'besar',
    isDark: false,
    balance: 725000,
    text: '''
31 27 04.30
31 27 46 87%
129 40 ovo
133 34 Halo, Sari
310 37 Saldo Rekening Utama
382 95 Rp 725.000
500 28 8884 7133 98
705 28 Transfer
706 34 Riwayat
706 34 Bayar
706 30 QRIS
873 39 Gratis biaya transfer s/d Rp 1.000.000
1046 35 Transaksi terakhir
1131 43 Bayar Kopi Senja
1182 24 22 Des 2026
1152 42 Rp 89.965.219
1283 35 Transfer masuk Budi
1335 24 16 Des 2026
1305 43 -Rp 4.233.972
1436 44 Transfer ke Kopi Senja
1488 24 14 Des 2026
1458 43 - Rp846
''',
  ),
  (
    app: 'bni',
    kind: 'kantong',
    isDark: true,
    balance: 1000,
    text: '''
21 17 00.11
21 17 4G 87%
86 26 BNI
89 22 Halo, Sari
207 19 Total Saldo
253 55 Rp1.000
439 27 Kantong Utama
438 28 Rp 1.000
514 29 Kantong Jajan
514 28 Rp 1.000
669 22 Riwayat
668 18 Transfer
668 18 Isi Saldo
669 20 ORIS
797 23 Transaksi terakhir
853 23 Transfer masuk PLN
888 16 27 Des 2026
868 28 - Rp454.051
955 23 Transfer masuk Budi
990 16 6 Des 2026
970 28 -Rp 62.000
1057 30 Pembayaran PLN
1072 28 Rp 785.692
1092 16 6 Des 2026
''',
  ),
  (
    app: 'bca',
    kind: 'kantong',
    isDark: false,
    balance: 823000,
    text: '''
27 26 12.10
27 26 4G 87%
117 48 myBCA
122 31 Halo, Sari
284 34 Total Uang
346 78 Rp 823.000,00
603 39 Kantong Utama
602 40 Rp 274.333
706 40 Kantong Jajan
706 40 Rp 164.600
918 32 Tagihan
919 31 Bayar
918 26 Pulsa
918 26 Transfer
1073 35 Gratis biaya transfer s/d Rp 1.000.000
1231 32 Transaksi terakhir
1356 22 3 Des 2026
1308 40 Pembayaran Rina
1328 40 -Rp2.208.000
1449 32 Transfer ke PLN
1496 22 13 Des 2026
1469 39 - Rp42.190
''',
  ),
  (
    app: 'gopay',
    kind: 'kecil',
    isDark: false,
    balance: 3000,
    text: '''
22 18 04.03
22 18 4G 87%
87 35 GoPay
93 23 Halo, Sari
211 19 Total Saldo
252 38 Rp3.000
398 23 Tagihan
398 23 Riwayat
398 23 Bayar
398 18 Tarik Tunai
512 26 Promo cashback hingga Rp100.000
629 23 Transaksi terakhir
688 28 Pembayaran Rina
724 16 9 Des 2026
702 28 +Rp 350.749
793 23 Transfer masuk Budi
830 16 27 Des 2026
808 28 -Rp3.952.267
900 28 Pembayaran Kopi Senja
936 16 13 Des 2026
914 28 - Rp 4.812
''',
  ),
  (
    app: 'ovo',
    kind: 'kantong',
    isDark: true,
    balance: 589000,
    text: '''
33 27 00.04
33 28 4G 87%
131 41 OVO
139 35 Halo, Sari
316 29 Total Saldo
390 96 Rp589.000
684 43 Kantong Utama
684 42 Rp 196.333
800 44 Kantong Jajan
801 42 Rp 117.800
1035 28 Isi Saldo
1034 29 Transfer
1035 35 Riwayat
1035 35 Tagihan
1206 38 Gratis biaya transfer s/d Rp 500.000
1381 36 Transaksi terakhir
1469 44 Transfer ke Warung Ibu
1524 24 3 Des 2026
1491 42 -Rp 2.128
1629 42 Pembayaran PLN
1683 24 6 Des 2026
1650 42 Rp728.649
''',
  ),
  (
    app: 'seabank',
    kind: 'poin',
    isDark: false,
    balance: 15837,
    text: '''
20 18 01.10
20 18 4G 87%
85 28 SeaBank
88 23 Halo, Sari
206 26 Saldo Rekening Utama
253 61 IDR 15,837.00
355 24 Koin
356 23 73.889
510 21 ORIS
510 23 Riwayat
510 18 Tarik Tunai
510 23 Bayar
622 26 Gratis biaya transfer s/d Rp 1.000.000
737 24 Transaksi terakhir
793 29 Bayar Warung Ibu
828 16 5 Des 2026
808 28 +Rp 984.129
895 29 Transfer ke Warung Ibu
910 28 -Rp 69.147.000
930 16 7 Des 2026
''',
  ),
  (
    app: 'ovo',
    kind: 'tanpa',
    isDark: false,
    balance: 5112000,
    text: '''
22 18 04.33
22 18 4G 87%
87 27 ovo
93 23 Halo, Sari
218 49 Rp5.112.000
384 18 Tarik Tunai
384 20 QRIS
384 23 Tagihan
384 18 Pulsa
498 26 Promo cashback hingga Rp25.000
615 23 Transaksi terakhir
674 28 Pembayaran Budi
688 28 Rp6.000
710 16 10 Des 2026
779 23 Transfer ke Rina
794 28 - Rp 239.000
816 16 7 Des 2026
922 16 28 Des 2026
886 28 Pembayaran Rina
900 28 Rp6.625
''',
  ),
  (
    app: 'dana',
    kind: 'kecil',
    isDark: false,
    balance: 70000,
    text: '''
32 25 00.49
32 25 4G 87%
131 37 DANA
137 33 Halo, Sari
314 36 Saldo Rekening Utama
369 55 Rp 70.000
586 34 Riwayat
586 26 Transfer
587 32 QRIS
586 34 Tagihan
758 36 Gratis biaya transfer s/d Rp 1.000.000
924 34 Transaksi terakhir
1054 23 3 Des 2026
1005 42 Pembayaran Rina
1024 41 +Rp898.180
1201 23 5 Des 2026
1152 42 Pembayaran Warung Ibu
1171 41 -Rp 2.727.353
''',
  ),
  (
    app: 'shopeepay',
    kind: 'besar',
    isDark: true,
    balance: 1000,
    text: '''
30 28 15.50
30 28 4G 87%
127 53 ShopeePay
132 35 Halo, Sari
689 36 Tagihan
690 35 Bayar
690 32 QRIS
685 43 Isi Saldo
883 36 Transaksi terakhir
967 45 Bayar Kopi Senja
989 44 Rp17.481
1019 26 27 Des 2026
1120 45 Transfer ke Kopi Senja
1172 26 6 Des 2026
1142 44 Rp 29.670.606
1273 45 Pembayaran Budi
1325 26 3 Des 2026
1295 44 -Rp922.995
''',
  ),
  (
    app: 'ovo',
    kind: 'poin',
    isDark: true,
    balance: 91079358,
    text: '''
32 25 11.44
31 27 4G 87%
130 39 OVO
137 33 Halo, Sari
760 27 Tarik Tunai
760 27 Isi Saldo
760 34 Riwayat
760 34 Tagihan
931 37 Gratis biaya transfer s/d Rp 500.000
1098 34 Transaksi terakhir
1179 34 Transfer ke Rina
1228 24 17 Des 2026
1198 42 -Rp74.325
1326 43 Transfer masuk Kopi Senja
1375 24 18 Des 2026
1345 42 -Rp 22.235
1473 34 Transfer masuk Budi
1522 24 7 Des 2026
1492 42 +Rp 5.065
''',
  ),
  (
    app: 'dana',
    kind: 'kantong',
    isDark: false,
    balance: 7775000,
    text: '''
20 18 03.15
20 18 4G 87%
86 26 DANA
88 23 Halo, Sari
206 20 Total Saldo
251 58 Rp 7.775.000,00
438 28 Kantong Utama
438 28 Rp 2.591.666
513 29 Kantong Jajan
514 28 Rp 1.555.000
668 23 Tagihan
668 18 Transfer
668 23 Bayar
668 21 ORIS
780 26 Gratis biaya transfer s/d Rp 1.000.000
895 24 Transaksi terakhir
951 24 Transfer masuk PLN
966 28 Rp1.457
986 16 20 Des 2026
1053 29 Pembayaran Rina
1088 16 27 Des 2026
1068 28 - Rp1.606.000
1155 29 Transfer masuk Warung
1191 23 Ibu
1170 28 - Rp
1226 16 6 Des 2026
1206 23 444.511
''',
  ),
  (
    app: 'bni',
    kind: 'besar',
    isDark: false,
    balance: 6540245,
    text: '''
31 26 1214
31 27 46 87%
129 39 BNI
133 34 Halo, Sari
310 30 Total Balance
382 75 6.540.245
500 28 1957 9656 29
705 27 Isi Saldo
706 34 Riwayat
705 27 Transfer
705 27 Pulsa
899 35 Transaksi terakhir
983 44 Pembayaran Warung Ibu
1035 24 21 Des 2026
1005 42 +Rp 363
1137 43 Bayar Kopi Senja
1188 24 15 Des 2026
1158 42 - Rp9.457
''',
  ),
];

/// Setiap baris teksnya ditulis sebagai "letak tinggi isi".
List<ScreenshotLine> linesOf(BalanceScreen screen) => [
  for (final line in screen.text.trim().split('\n'))
    if (line.split(' ') case [final top, final height, ...final words])
      ScreenshotLine(
        text: words.join(' '),
        top: double.parse(top),
        height: double.parse(height),
      ),
];
