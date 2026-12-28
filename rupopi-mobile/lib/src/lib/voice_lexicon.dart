import '../data/category_catalog.dart';
import 'voice_words.dart';

/// Kosakata lisan per kategori, melengkapi kata kunci di [CategoryCatalog].
class VoiceLexicon {
  VoiceLexicon._();

  static const Map<String, List<String>> _spoken = {
    'food': [
      'sarapan', 'makan pagi', 'makan siang', 'makan malam', 'makanan', //
      'minuman', 'jajan', 'jajanan', 'cemilan', 'camilan', 'ngemil', 'ngopi', //
      'es teh', 'es kopi', 'es krim', 'es jeruk', 'es buah', 'es', 'teh', //
      'jus', 'susu kopi', 'martabak', 'terang bulan', 'sate', 'soto', 'sop', //
      'rawon', 'rendang', 'gulai', 'geprek', 'padang', 'nasi padang', //
      'seblak', 'cilok', 'cireng', 'cimol', 'batagor', 'siomay', 'siomai', //
      'pempek', 'dimsum', 'gorengan', 'risol', 'lontong', 'ketoprak', //
      'gado gado', 'pecel', 'pecel lele', 'lele', 'bebek', 'ikan bakar', //
      'seafood', 'bubur', 'ramen', 'sushi', 'udon', 'steak', 'burger', //
      'pizza', 'kebab', 'hotdog', 'spaghetti', 'pasta', 'donat', 'kue', //
      'brownies', 'cokelat', 'coklat', 'puding', 'salad', 'rujak', //
      'kantin', 'angkringan', 'restoran', 'rumah makan', 'kafe', 'warkop', //
      'katering', 'catering', 'prasmanan', 'mi ayam', 'mie ayam', //
      'gacoan', 'richeese', 'pizza hut', 'burger king', 'jco', 'dunkin', //
      'point coffee', 'kopi susu', 'kopi kenangan', 'tomoro', 'boba', //
      'thai tea', 'matcha', 'traktir', 'buka puasa', 'bukber', 'sahur', //
      'takjil', 'makan bareng', 'permen', 'keripik', 'kerupuk', 'gofood', //
      'grabfood', 'shopeefood', 'mcd', 'mekdi', 'roti bakar', 'ayam geprek',
    ],
    'groceries': [
      'belanja bulanan', 'belanja harian', 'belanja mingguan', 'sayur', //
      'sayuran', 'buah', 'daging', 'ikan', 'tahu', 'tempe', 'cabai', 'cabe', //
      'bawang', 'garam', 'kecap', 'saus', 'tepung', 'mentega', 'gas', //
      'gas elpiji', 'elpiji', 'lpg', 'galon', 'air galon', 'air minum', //
      'air mineral', 'odol', 'pasta gigi', 'sikat gigi', 'sampo', 'pewangi', //
      'pembersih', 'tisu', 'popok', 'pampers', 'pembalut', 'susu bayi', //
      'susu formula', 'sunlight', 'rinso', 'telor', 'hypermart', 'yogya', //
      'tip top', 'lottemart', 'aeon', 'family mart', 'lawson', 'circle k', //
      'minyak goreng', 'beras', 'pasar',
    ],
    'transport': [
      'goride', 'gocar', 'grab bike', 'grabbike', 'grab car', 'grabcar', //
      'grab ke', 'angkot', 'bus', 'bis', 'busway', 'krl', 'lrt', 'commuter', //
      'commuter line', 'kommuter', 'damri', 'travel', 'taksi', 'taxi', //
      'becak', 'ojol', 'ojek online', 'ngojek ke', 'tambal ban', //
      'ganti ban', 'ban', //
      'oli', 'ganti oli', 'aki', 'cuci motor', 'cuci mobil', 'etoll', //
      'e toll', 'e-toll', 'emoney', 'e money', 'flazz', 'tiket kereta', //
      'tiket pesawat', 'tiket bus', 'tiket travel', 'tiket kapal', //
      'pesawat', 'kapal', 'feri', 'ferry', 'bandara', 'terminal', //
      'stasiun', 'ongkos', 'servis motor', 'servis mobil', 'service motor', //
      'service mobil', 'sparepart', 'stnk', 'pajak motor', 'pajak mobil', //
      'sim', 'rental mobil', 'sewa mobil', 'sewa motor', 'indrive', 'vivo', //
      'isi bensin', 'solar', 'dexlite',
    ],
    'bills': [
      'kuota', 'internet', 'bayar kos', 'kosan', 'uang kos', 'bayar listrik', //
      'bayar air', 'air pdam', 'token listrik', 'tagihan', 'cicilan', //
      'nyicil', 'angsuran', 'pajak', 'pbb', 'sampah', 'uang sampah', //
      'keamanan', 'ipl', 'arisan', 'kredit', 'kartu kredit', 'paylater', //
      'spaylater', 'pinjaman', 'kpr', 'paket internet', 'telepon', 'telpon', //
      'by u', 'byu', 'tri', 'axis', 'smartfren', 'myrepublic', 'pascabayar', //
      'ngontrak', 'apartemen', 'sewa rumah', 'sewa kamar', 'sewa',
    ],
    'health': [
      'berobat', 'periksa', 'cek', 'puskesmas', 'gym', 'fitness', 'nge gym', //
      'skincare', 'masker', 'dokter gigi', 'gigi', 'kontrol', 'suntik', //
      'vaksin', 'imunisasi', 'terapi', 'pijat', 'urut', 'psikolog', //
      'kacamata', 'softlens', 'tolak angin', 'betadine', 'plester', //
      'suplemen', 'jamu', 'usg', 'laboratorium', 'bidan', 'posyandu',
    ],
    'entertainment': [
      'nonton', 'karaoke', 'top up game', 'topup game', 'mlbb', //
      'mobile legends', 'free fire', 'ff', 'pubg', 'genshin', 'roblox', //
      'robux', 'diamond', 'valorant', 'langganan', 'premium', 'billiard', //
      'biliar', 'bowling', 'padel', 'futsal', 'badminton', 'bulu tangkis', //
      'mini soccer', 'renang', 'berenang', 'main', 'mancing', 'wisata', //
      'liburan', 'tiket masuk', 'tiket konser', 'tiket nonton', 'pantai', //
      'dufan', 'timezone', 'hotel', 'villa', 'penginapan', 'staycation', //
      'vidio', 'viu', 'wetv', 'hbo', 'chatgpt', 'canva', 'joox', 'warnet', //
      'playstation', 'rental ps', 'komik', 'webtoon', 'film',
    ],
    'shopping': [
      'kaos', 'kemeja', 'celana', 'jaket', 'hoodie', 'rok', 'gamis', //
      'hijab', 'jilbab', 'kerudung', 'tas', 'dompet baru', 'topi', 'sandal', //
      'kaos kaki', 'jam tangan', 'helm', 'charger', 'casing', 'case hp', //
      'kabel', 'headset', 'earphone', 'tws', 'speaker', 'powerbank', //
      'laptop', 'hp', 'hape', 'handphone', 'iphone', 'samsung', 'xiaomi', //
      'tablet', 'mouse', 'keyboard', 'monitor', 'printer', 'kado', //
      'hadiah', 'bunga', 'boneka', 'mainan', 'parfum', 'makeup', 'make up', //
      'lipstik', 'kosmetik', 'online shop', 'belanja online', 'tiktok shop', //
      'olshop', 'perabot', 'kasur', 'bantal', 'lemari', 'meja', 'kursi', //
      'kipas', 'kulkas', 'mesin cuci', 'sprei', 'gelang', 'cincin',
    ],
    'education': [
      'les', 'bimbel', 'sekolah', 'uang sekolah', 'kuliah', 'ukt', //
      'semesteran', 'seminar', 'workshop', 'pelatihan', 'kelas online', //
      'ujian', 'wisuda', 'skripsi', 'jilid', 'print', 'ngeprint', //
      'fotocopy', 'foto copy', 'pulpen', 'pensil', 'penggaris', 'novel', //
      'seragam', 'study tour', 'ngaji', 'sertifikasi',
    ],
    'ride_cost': [
      'bensin ojol', 'bensin ngojek', 'servis ojol', 'kuota ojol', //
      'potongan aplikasi', 'setoran motor', 'top up saldo driver',
    ],
    'savings_out': [
      'menabung', 'tabung', 'celengan', 'beli saham', 'beli emas', //
      'investasi', 'saham', 'kripto', 'crypto', 'bitcoin', 'bibit', 'ajaib', //
      'dana darurat', 'dana pensiun', 'antam',
    ],
  };

  static const Map<String, List<String>> _income = {
    'salary': [
      'gaji', 'gajian', 'honor', 'upah', 'bayaran', 'uang lembur', 'lembur', //
      'uang makan kantor', 'tunjangan', 'payroll',
    ],
    'freelance': [
      'freelance', 'proyek', 'project', 'klien', 'client', 'desain', 'jasa', //
      'komisi', 'endorse', 'side job', 'sampingan', 'ngajar', 'orderan',
    ],
    'ride_income': [
      'narik', 'hasil narik', 'dapat narik', 'dapet narik', 'narik ojol', //
      'narik gojek', 'narik grab', 'ngojek', 'ngojol', 'hasil ojol', //
      'hasil ngojek', 'orderan ojol', 'orderan gojek', 'orderan grab', //
      'insentif driver', 'tip driver', 'tip penumpang',
    ],
    'investment': [
      'dividen', 'investasi', 'saham', 'reksadana', 'bunga', 'profit', //
      'cuan', 'deposito', 'kupon', 'bagi hasil', 'trading',
    ],
    'bonus': [
      'bonus', 'cashback', 'thr', 'hadiah', 'rejeki', 'rezeki', 'insentif', //
      'angpao', 'angpau', 'giveaway', 'menang',
    ],
  };

  /// Kata berdiri sendiri yang bisa menipu: "tiket kereta" bukan hiburan.
  static const _weak = {
    'tiket', 'air', 'toko', 'minyak', 'buah', 'main', 'cek', 'premium', //
    'apple', 'lab', 'warung', 'pasar', 'paket', 'susu', 'es', 'sewa', //
    'meja', 'indomaret', 'alfamart', 'alfamidi', 'superindo', 'shopee', //
    'tokopedia', 'lazada', 'mart', 'minimarket', 'supermarket', 'ikan', //
    'grab', 'gojek', 'kontrol', 'jilid', 'tablet', 'kelas', 'rs', 'ace', //
    'sekolah', 'kampus', 'kuliah', 'hotel', 'bandara', 'stasiun', //
    'terminal', 'pantai', 'hero', 'jalan', 'kredit', 'sim', 'tri', 'bp',
  };

  static final Map<String, List<(List<String>, int)>> _expenseIndex = () {
    final index = <String, List<(List<String>, int)>>{};
    for (final category in CategoryCatalog.expenseCategories) {
      final phrases = {...category.keywords, ...?_spoken[category.id]};
      index[category.id] = [for (final phrase in phrases) _entry(phrase)];
    }
    return index;
  }();

  static final Map<String, List<(List<String>, int)>> _incomeIndex = {
    for (final MapEntry(:key, :value) in _income.entries)
      key: [for (final phrase in value) _entry(phrase)],
  };

  static (List<String>, int) _entry(String phrase) {
    final parts = phrase.toLowerCase().split(RegExp(r'[\s-]+'));
    final weight = parts.length > 1 ? 10 : (_weak.contains(phrase) ? 3 : 6);
    return (parts, weight);
  }

  static const _suffixes = ['nya', 'an', 'in'];

  /// Kekuatan kecocokan satu kata: persis, berakhiran, atau mirip bunyinya.
  static double _match(String spoken, String keyword) {
    if (spoken == keyword) return 1;
    for (final suffix in _suffixes) {
      if (spoken.length == keyword.length + suffix.length &&
          keyword.length >= 4 &&
          spoken.startsWith(keyword) &&
          spoken.endsWith(suffix)) {
        return 0.9;
      }
    }
    if (keyword.length < 5 ||
        spoken.length < 5 ||
        (keyword.length - spoken.length).abs() > 2) {
      return 0;
    }
    final alike = VoiceWords.alike(spoken, keyword);
    return alike >= 0.83 ? 0.6 : 0;
  }

  static double _score(List<String> words, List<(List<String>, int)> entries) {
    var total = 0.0;
    for (final (parts, weight) in entries) {
      var best = 0.0;
      for (var i = 0; i + parts.length <= words.length; i++) {
        var fit = 1.0;
        for (var j = 0; j < parts.length && fit > 0; j++) {
          final m = _match(words[i + j], parts[j]);
          fit = m < fit ? m : fit;
        }
        if (fit == 0) continue;
        // Benda disebut lebih dulu daripada tempatnya.
        final isPlace =
            i > 0 && const {'di', 'ke', 'dari'}.contains(words[i - 1]);
        final value = weight * fit * (isPlace ? 0.6 : 1) - i * 0.12;
        if (value > best) best = value;
      }
      total += best;
    }
    return total;
  }

  static String? _best(
    List<String> words,
    Map<String, List<(List<String>, int)>> index,
  ) {
    String? id;
    var best = 0.5;
    index.forEach((category, entries) {
      final score = _score(words, entries);
      if (score > best) {
        best = score;
        id = category;
      }
    });
    return id;
  }

  /// "Bensin narik" itu modal ojol, sekuat apa pun kata bensinnya.
  static String? expenseCategory(List<String> words) =>
      words.any(const {'narik', 'ngojol'}.contains)
      ? CategoryCatalog.rideCostId
      : _best(words, _expenseIndex);

  static String? incomeCategory(List<String> words) =>
      _best(words, _incomeIndex);

  /// Apakah kata ini sudah punya arti belanja sendiri, misalnya dompet yang
  /// diberi nama "Jajan".
  static bool isEverydayWord(String word) => _expenseIndex.values.any(
    (entries) =>
        entries.any((entry) => entry.$1.length == 1 && entry.$1.first == word),
  );
}
