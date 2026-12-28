# Tes aturan Firestore

Memeriksa `../firestore.rules` dengan emulator resmi Firebase di laptop. Nama
proyeknya `demo-rupopi`; awalan `demo-` membuat Firebase menolak terhubung ke
proyek sungguhan, jadi data pengguna tidak mungkin tersentuh.

Butuh Node 24.12 ke atas dan Java 21 ke atas. Di Mac, Java-nya dipasang dengan:

```bash
brew install openjdk@21
export PATH="$(brew --prefix openjdk@21)/bin:$PATH"
```

Baris `export` berlaku untuk jendela Terminal itu saja.

```bash
npm install
npm test        # aturan akses
npm run beban   # uji beban di laptop, bukan bukti kemampuan server asli
```
