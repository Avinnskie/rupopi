import '../data/category_catalog.dart';
import '../data/transaction_model.dart';
import '../data/wallet_model.dart';

/// Structured transaction draft inferred from a user's spoken Indonesian phrase.
class ParsedVoiceTransaction {
  const ParsedVoiceTransaction({
    required this.rawTranscript,
    required this.type,
    required this.amount,
    required this.title,
    required this.categoryId,
    this.sourceWalletId,
    this.destinationWalletId,
    required this.confidence,
    this.isTopUp = false,
    this.detectedBrandHint,
  });

  final String rawTranscript;
  final TransactionType type;
  final double amount;
  final String title;
  final String categoryId;
  final String? sourceWalletId;
  final String? destinationWalletId;
  final double confidence;
  final bool isTopUp;
  final String? detectedBrandHint;

  bool get hasAmount => amount > 0;
}

/// Extensible parser interface so Rupopi can run an instant Rp 0 on-device
/// parser by default and optionally plug in a cloud AI parser (e.g. Gemini)
/// later for multi-item / complex voice transcripts without changing any UI.
abstract class VoiceExpenseParser {
  Future<ParsedVoiceTransaction> parse(
    String transcript, {
    required List<WalletModel> wallets,
    String? defaultWalletId,
  });
}

/// Fast, offline-ready Indonesian natural-language voice parser for Rupopi.
///
/// Supports:
/// - Digit amounts with Indonesian separators (`25.000`, `1.500.000`, `25rb`,
///   `50k`, `1,5 juta`, `2.5jt`)
/// - Spoken Indonesian numerals (`dua puluh lima ribu`, `seratus lima puluh ribu`,
///   `satu juta dua ratus ribu`, `setengah juta`, `dua setengah juta`)
/// - Indonesian everyday slang (`gopek`, `seceng`, `goceng`, `ceban`, `noban`,
///   `goban`, `cepek`, `gocap ribu`, `gopek ribu`)
/// - Auto-detection of `expense`, `income`, and `transfer` (Top Up cash/bank
///   to e-wallet or between own wallets)
/// - Auto-matching user wallets by custom name or type aliases (`tunai`,
///   `BCA`, `DANA`, `GoPay`, `OVO`, `ShopeePay`, `rekening`, `e-wallet`)
class LocalIndonesianVoiceParser implements VoiceExpenseParser {
  const LocalIndonesianVoiceParser();

  @override
  Future<ParsedVoiceTransaction> parse(
    String transcript, {
    required List<WalletModel> wallets,
    String? defaultWalletId,
  }) async {
    return parseSync(
      transcript,
      wallets: wallets,
      defaultWalletId: defaultWalletId,
    );
  }

  ParsedVoiceTransaction parseSync(
    String transcript, {
    required List<WalletModel> wallets,
    String? defaultWalletId,
  }) {
    final trimmed = transcript.trim();
    if (trimmed.isEmpty) {
      return ParsedVoiceTransaction(
        rawTranscript: '',
        type: TransactionType.expense,
        amount: 0,
        title: '',
        categoryId: 'food',
        sourceWalletId: _resolveFallbackWalletId(wallets, defaultWalletId),
        confidence: 0,
      );
    }

    final lower = trimmed.toLowerCase();
    final amountMatch = _extractAmount(trimmed);
    final amount = amountMatch?.value ?? 0;

    final typeInfo = _detectTransactionType(lower, wallets);
    final walletSelection = _matchWallets(
      lower: lower,
      type: typeInfo.type,
      isTopUp: typeInfo.isTopUp,
      wallets: wallets,
      defaultWalletId: defaultWalletId,
    );

    final categoryId = _inferCategory(
      lower: lower,
      type: typeInfo.type,
    );

    final title = _extractCleanTitle(
      original: trimmed,
      amountMatch: amountMatch,
      type: typeInfo.type,
      isTopUp: typeInfo.isTopUp,
      categoryId: categoryId,
      wallets: wallets,
      matchedWalletTokens: walletSelection.matchedTokens,
      destinationWalletId: walletSelection.destinationWalletId,
      brandHint: typeInfo.brandHint,
    );

    var confidence = 0.0;
    if (amount > 0) confidence += 0.55;
    if (title.isNotEmpty) confidence += 0.20;
    if (walletSelection.matchedExplicitly) confidence += 0.15;
    if (categoryId != 'other_expense' && categoryId != 'other_income') {
      confidence += 0.10;
    }

    return ParsedVoiceTransaction(
      rawTranscript: trimmed,
      type: typeInfo.type,
      amount: amount,
      title: title,
      categoryId: categoryId,
      sourceWalletId: walletSelection.sourceWalletId,
      destinationWalletId: walletSelection.destinationWalletId,
      confidence: confidence.clamp(0.0, 1.0),
      isTopUp: typeInfo.isTopUp,
      detectedBrandHint: typeInfo.brandHint,
    );
  }

  // ---------------------------------------------------------------------------
  // 1. Amount Extraction (digits + spoken Indonesian + slang)
  // ---------------------------------------------------------------------------

  static const Map<String, double> _unitWords = {
    'nol': 0,
    'kosong': 0,
    'satu': 1,
    'dua': 2,
    'tiga': 3,
    'empat': 4,
    'lima': 5,
    'enam': 6,
    'tujuh': 7,
    'delapan': 8,
    'sembilan': 9,
    'sepuluh': 10,
    'sebelas': 11,
  };

  static const Map<String, double> _largeScales = {
    'ribu': 1000,
    'rb': 1000,
    'k': 1000,
    'juta': 1000000,
    'jt': 1000000,
    'miliar': 1000000000,
    'milyar': 1000000000,
  };

  static const Map<String, double> _slangStandalone = {
    'gopek': 500,
    'seceng': 1000,
    'noceng': 2000,
    'samceng': 3000,
    'goceng': 5000,
    'ceban': 10000,
    'noban': 20000,
    'goban': 50000,
    'cepek': 100000,
  };

  static const Map<String, double> _slangBeforeScale = {
    'gopek': 500,
    'gocap': 50,
    'cepek': 100,
  };

  _AmountMatch? _extractAmount(String text) {
    final tokens = _tokenizeForNumbers(text);
    if (tokens.isEmpty) return null;

    final candidates = <_AmountMatch>[];
    var i = 0;
    while (i < tokens.length) {
      if (!_canStartAmount(tokens, i)) {
        i++;
        continue;
      }

      var hasCurrencyPrefix = false;
      var spanStart = tokens[i].start;
      var cursor = i;

      if (tokens[cursor].text == 'rp' || tokens[cursor].text == 'rupiah') {
        hasCurrencyPrefix = true;
        cursor++;
        if (cursor >= tokens.length || !_isNumberCoreToken(tokens, cursor)) {
          i++;
          continue;
        }
      }

      double total = 0;
      double group = 0;
      double current = 0;
      double lastLargeScale = 0;
      var hasScaleOrSlang = false;
      var hasFormattedThousand = false;
      var consumed = 0;
      var spanEnd = spanStart;

      while (cursor < tokens.length) {
        final tok = tokens[cursor];
        final w = tok.text;
        final nextW = cursor + 1 < tokens.length ? tokens[cursor + 1].text : '';

        // Stop if a standalone "rupiah" follows the number — consume it cleanly
        if ((w == 'rupiah' || w == 'rp') && consumed > 0) {
          hasCurrencyPrefix = true;
          spanEnd = tok.end;
          cursor++;
          break;
        }

        // Slang followed by ribu/rb (e.g. "cepek ribu", "gopek ribu", "gocap ribu")
        if (_slangBeforeScale.containsKey(w) &&
            (nextW == 'ribu' || nextW == 'rb')) {
          final base = _slangBeforeScale[w]!;
          total += base * 1000;
          lastLargeScale = 1000;
          hasScaleOrSlang = true;
          spanEnd = tokens[cursor + 1].end;
          consumed += 2;
          cursor += 2;
          continue;
        }

        // Standalone slang (e.g. "goceng", "ceban", "goban", "cepek")
        if (_slangStandalone.containsKey(w)) {
          total += _slangStandalone[w]!;
          hasScaleOrSlang = true;
          spanEnd = tok.end;
          consumed++;
          cursor++;
          continue;
        }

        // Prefix compound words ("seratus", "seribu", "sejuta")
        if (w == 'seratus') {
          group += 100;
          hasScaleOrSlang = true;
          spanEnd = tok.end;
          consumed++;
          cursor++;
          continue;
        }
        if (w == 'seribu') {
          total += 1000;
          lastLargeScale = 1000;
          hasScaleOrSlang = true;
          spanEnd = tok.end;
          consumed++;
          cursor++;
          continue;
        }
        if (w == 'sejuta') {
          total += 1000000;
          lastLargeScale = 1000000;
          hasScaleOrSlang = true;
          spanEnd = tok.end;
          consumed++;
          cursor++;
          continue;
        }
        if (w == 'seperempat') {
          if (_largeScales.containsKey(nextW)) {
            current += 0.25;
            hasScaleOrSlang = true;
            spanEnd = tok.end;
            consumed++;
            cursor++;
            continue;
          }
          break;
        }
        if (w == 'setengah') {
          if (_largeScales.containsKey(nextW)) {
            current += 0.5;
            hasScaleOrSlang = true;
            spanEnd = tok.end;
            consumed++;
            cursor++;
            continue;
          }
          if (lastLargeScale >= 1000) {
            total += lastLargeScale * 0.5;
            lastLargeScale = 0;
            hasScaleOrSlang = true;
            spanEnd = tok.end;
            consumed++;
            cursor++;
            continue;
          }
          break;
        }

        // Unit words ("satu" .. "sebelas")
        if (_unitWords.containsKey(w)) {
          if (current > 0) {
            group += current;
          }
          current = _unitWords[w]!;
          spanEnd = tok.end;
          consumed++;
          cursor++;
          continue;
        }

        // Small Indonesian multipliers ("belas", "puluh", "ratus")
        if (w == 'belas') {
          final base = current == 0 ? 1 : current;
          group += base + 10;
          current = 0;
          hasScaleOrSlang = true;
          spanEnd = tok.end;
          consumed++;
          cursor++;
          continue;
        }
        if (w == 'puluh') {
          final base = current == 0 ? 1 : current;
          group += base * 10;
          current = 0;
          hasScaleOrSlang = true;
          spanEnd = tok.end;
          consumed++;
          cursor++;
          continue;
        }
        if (w == 'ratus') {
          final base = current == 0 ? 1 : current;
          group += base * 100;
          current = 0;
          hasScaleOrSlang = true;
          spanEnd = tok.end;
          consumed++;
          cursor++;
          continue;
        }

        // Large multipliers ("ribu", "rb", "k", "juta", "jt", "miliar")
        if (_largeScales.containsKey(w)) {
          final scale = _largeScales[w]!;
          // Avoid matching a lone "k" without a preceding number
          if (w == 'k' && consumed == 0) break;
          final chunk = (group + current) == 0 ? 1.0 : (group + current);
          total += chunk * scale;
          group = 0;
          current = 0;
          lastLargeScale = scale;
          hasScaleOrSlang = true;
          spanEnd = tok.end;
          consumed++;
          cursor++;
          continue;
        }

        // Numeric digit token (e.g. "25", "25.000", "1,5", "100.000,-")
        final numeric = _parseNumericToken(
          w,
          followedByScale: _largeScales.containsKey(nextW) ||
              nextW == 'ratus' ||
              nextW == 'puluh',
        );
        if (numeric != null) {
          // If we already have an unrelated standalone large number and this
          // is another digit token not continuing a scale, stop the run.
          if (current > 0 && lastLargeScale == 0 && !hasScaleOrSlang) {
            break;
          }
          if (numeric.isFormattedThousand) hasFormattedThousand = true;
          current = numeric.value;
          spanEnd = tok.end;
          consumed++;
          cursor++;
          continue;
        }

        break;
      }

      if (consumed > 0) {
        final value = (total + group + current).roundToDouble();
        if (value > 0) {
          final priority = _scoreAmountCandidate(
            value: value,
            hasCurrencyPrefix: hasCurrencyPrefix,
            hasScaleOrSlang: hasScaleOrSlang,
            hasFormattedThousand: hasFormattedThousand,
            tokenCount: consumed,
          );
          if (priority > 0) {
            candidates.add(
              _AmountMatch(
                value: value,
                start: spanStart,
                end: spanEnd,
                priority: priority,
              ),
            );
          }
        }
        i = cursor;
      } else {
        i++;
      }
    }

    if (candidates.isEmpty) return null;
    candidates.sort((a, b) {
      final p = b.priority.compareTo(a.priority);
      if (p != 0) return p;
      return b.value.compareTo(a.value);
    });
    return candidates.first;
  }

  int _scoreAmountCandidate({
    required double value,
    required bool hasCurrencyPrefix,
    required bool hasScaleOrSlang,
    required bool hasFormattedThousand,
    required int tokenCount,
  }) {
    // Reject tiny bare quantities like "2 gelas" or "3 porsi" unless Rp was
    // explicitly spoken right before them.
    if (!hasCurrencyPrefix && !hasScaleOrSlang && !hasFormattedThousand) {
      if (value < 500) return 0;
    }
    var score = 10;
    if (hasCurrencyPrefix) score += 35;
    if (hasScaleOrSlang) score += 40;
    if (hasFormattedThousand) score += 30;
    if (value >= 1000) score += 15;
    if (tokenCount >= 2) score += 5;
    return score;
  }

  bool _canStartAmount(List<_SpanToken> tokens, int idx) {
    final w = tokens[idx].text;
    if (w == 'rp' || w == 'rupiah') return true;
    return _isNumberCoreToken(tokens, idx);
  }

  bool _isNumberCoreToken(List<_SpanToken> tokens, int idx) {
    final w = tokens[idx].text;
    final nextW = idx + 1 < tokens.length ? tokens[idx + 1].text : '';
    if (_unitWords.containsKey(w)) return true;
    if (_slangStandalone.containsKey(w)) return true;
    if (_slangBeforeScale.containsKey(w) &&
        (nextW == 'ribu' || nextW == 'rb')) {
      return true;
    }
    if (w == 'seratus' || w == 'seribu' || w == 'sejuta') return true;
    if ((w == 'setengah' || w == 'seperempat') &&
        _largeScales.containsKey(nextW)) {
      return true;
    }
    return _parseNumericToken(
          w,
          followedByScale: _largeScales.containsKey(nextW),
        ) !=
        null;
  }

  _NumericTokenValue? _parseNumericToken(
    String token, {
    required bool followedByScale,
  }) {
    var cleaned = token.replaceAll(',-', '').replaceAll('.-', '');
    if (cleaned.isEmpty) return null;
    if (!RegExp(r'^\d+([.,]\d+)*$').hasMatch(cleaned)) return null;

    // Strip trailing ",00" cents on Indonesian currency format
    if (RegExp(r',\d{2}$').hasMatch(cleaned) && !followedByScale) {
      cleaned = cleaned.substring(0, cleaned.length - 3);
    }

    // Indonesian thousand-grouped number e.g. "25.000", "1.500.000"
    if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(cleaned)) {
      final raw = double.tryParse(cleaned.replaceAll('.', ''));
      if (raw == null) return null;
      return _NumericTokenValue(value: raw, isFormattedThousand: true);
    }

    // Decimal before multiplier e.g. "1,5 juta", "2.5rb", "25,5 ribu"
    if (followedByScale && RegExp(r'^\d+[.,]\d{1,2}$').hasMatch(cleaned)) {
      final raw = double.tryParse(cleaned.replaceAll(',', '.'));
      if (raw == null) return null;
      return _NumericTokenValue(value: raw, isFormattedThousand: false);
    }

    // Comma thousand-grouped fallback e.g. "25,000"
    if (RegExp(r'^\d{1,3}(,\d{3})+$').hasMatch(cleaned)) {
      final raw = double.tryParse(cleaned.replaceAll(',', ''));
      if (raw == null) return null;
      return _NumericTokenValue(value: raw, isFormattedThousand: true);
    }

    final plain = double.tryParse(cleaned);
    if (plain == null) return null;
    return _NumericTokenValue(value: plain, isFormattedThousand: false);
  }

  /// Splits transcript into lowercase tokens with exact character spans,
  /// separating fused forms like `rp25.000`, `28rb`, `50k`, `1,5jt`.
  List<_SpanToken> _tokenizeForNumbers(String text) {
    final result = <_SpanToken>[];
    final wordRegex = RegExp(r'[A-Za-z0-9.,\-]+');
    for (final m in wordRegex.allMatches(text)) {
      var raw = m.group(0)!;
      var start = m.start;
      var end = m.end;

      // Trim stray trailing punctuation except ",-"
      while (raw.isNotEmpty &&
          (raw.endsWith('.') || raw.endsWith(',') || raw.endsWith('-')) &&
          !raw.endsWith(',-')) {
        raw = raw.substring(0, raw.length - 1);
        end--;
      }
      if (raw.isEmpty) continue;

      final lower = raw.toLowerCase();

      // Split leading "rp" fused with digits e.g. "rp25.000", "rp50rb"
      final rpFused = RegExp(r'^(rp\.?)(\d.*)$').firstMatch(lower);
      if (rpFused != null) {
        final rpLen = rpFused.group(1)!.length;
        result.add(_SpanToken('rp', start, start + rpLen));
        final rest = rpFused.group(2)!;
        _pushPossibleFusedScale(rest, start + rpLen, end, result);
        continue;
      }

      _pushPossibleFusedScale(lower, start, end, result);
    }
    return result;
  }

  void _pushPossibleFusedScale(
    String lower,
    int start,
    int end,
    List<_SpanToken> out,
  ) {
    final fused = RegExp(
      r'^(\d+(?:[.,]\d+)?)(rb|ribu|k|jt|juta|miliar|milyar)$',
    ).firstMatch(lower);
    if (fused != null) {
      final numPart = fused.group(1)!;
      final unitPart = fused.group(2)!;
      out.add(_SpanToken(numPart, start, start + numPart.length));
      out.add(_SpanToken(unitPart, start + numPart.length, end));
      return;
    }
    out.add(_SpanToken(lower, start, end));
  }

  // ---------------------------------------------------------------------------
  // 2. Transaction Type Detection (Expense / Income / Top Up Transfer)
  // ---------------------------------------------------------------------------

  static const List<String> _ewalletBrands = [
    'dana',
    'gopay',
    'ovo',
    'shopeepay',
    'linkaja',
    'isaku',
    'e-wallet',
    'ewallet',
  ];

  static const List<String> _incomeKeywords = [
    'gaji',
    'gajian',
    'honor',
    'bonus',
    'cashback',
    'dividen',
    'pemasukan',
    'terima',
    'diterima',
    'dapat',
    'dapet',
    'dibayar',
    'komisi',
    'kiriman',
    'uang saku',
    'uang jajan masuk',
    'saldo masuk',
    'masuk rekening',
    'masuk saldo',
    'freelance',
    'proyek',
    'project',
    'jualan',
    'omzet',
    'thr',
  ];

  static const List<String> _transferKeywords = [
    'top up',
    'topup',
    'top-up',
    'pindah saldo',
    'pindahkan saldo',
    'mindahin saldo',
    'setor tunai',
    'tarik tunai',
  ];

  _TypeDetection _detectTransactionType(
    String lower,
    List<WalletModel> wallets,
  ) {
    String? brandHint;
    for (final brand in _ewalletBrands) {
      if (_containsWord(lower, brand)) {
        brandHint = _formatBrandLabel(brand);
        break;
      }
    }

    // Explicit Top Up / Move Balance triggers
    for (final kw in _transferKeywords) {
      if (lower.contains(kw)) {
        return _TypeDetection(
          type: TransactionType.transfer,
          isTopUp: !lower.contains('tarik tunai'),
          brandHint: brandHint,
        );
      }
    }

    // "isi saldo <e-wallet> dari <source>" -> Top Up transfer
    if (lower.contains('isi saldo') || lower.contains('isi ulang saldo')) {
      final hasFrom = _containsWord(lower, 'dari');
      final mentionsEwallet = brandHint != null;
      if (hasFrom || (mentionsEwallet && wallets.length >= 2)) {
        return _TypeDetection(
          type: TransactionType.transfer,
          isTopUp: true,
          brandHint: brandHint,
        );
      }
      return const _TypeDetection(
        type: TransactionType.income,
        isTopUp: false,
      );
    }

    // "transfer dari X ke Y" -> transfer between own wallets when both resolve
    if (_containsWord(lower, 'transfer') || _containsWord(lower, 'tf')) {
      final isReceiving =
          _containsWord(lower, 'terima') ||
          _containsWord(lower, 'dapat') ||
          _containsWord(lower, 'dapet') ||
          _containsWord(lower, 'masuk');
      if (isReceiving) {
        return const _TypeDetection(
          type: TransactionType.income,
          isTopUp: false,
        );
      }
      if (_containsWord(lower, 'dari') && _containsWord(lower, 'ke')) {
        return _TypeDetection(
          type: TransactionType.transfer,
          isTopUp: brandHint != null,
          brandHint: brandHint,
        );
      }
    }

    // Income detection
    for (final kw in _incomeKeywords) {
      if (lower.contains(kw)) {
        return const _TypeDetection(
          type: TransactionType.income,
          isTopUp: false,
        );
      }
    }

    return const _TypeDetection(
      type: TransactionType.expense,
      isTopUp: false,
    );
  }

  // ---------------------------------------------------------------------------
  // 3. Wallet Matching (by custom name or wallet type aliases)
  // ---------------------------------------------------------------------------

  static const Map<WalletType, List<String>> _walletTypeAliases = {
    WalletType.cash: [
      'dompet tunai',
      'uang tunai',
      'uang cash',
      'tunai',
      'cash',
      'kontan',
    ],
    WalletType.ewallet: [
      'dompet digital',
      'e-wallet',
      'ewallet',
      'shopeepay',
      'gopay',
      'linkaja',
      'dana',
      'ovo',
      'qris',
    ],
    WalletType.bank: [
      'rekening utama',
      'rekening bank',
      'm-banking',
      'mbanking',
      'rekening',
      'seabank',
      'mandiri',
      'permata',
      'jenius',
      'livin',
      'debit',
      'bank',
      'cimb',
      'jago',
      'bca',
      'bri',
      'bni',
      'bsi',
      'blu',
      'atm',
    ],
  };

  _WalletSelection _matchWallets({
    required String lower,
    required TransactionType type,
    required bool isTopUp,
    required List<WalletModel> wallets,
    String? defaultWalletId,
  }) {
    if (wallets.isEmpty) {
      return const _WalletSelection(
        sourceWalletId: null,
        destinationWalletId: null,
        matchedExplicitly: false,
        matchedTokens: [],
      );
    }

    final matchedTokens = <String>[];

    if (type == TransactionType.transfer) {
      WalletModel? source;
      WalletModel? dest;

      // Try clause-based parsing ("dari <source>" and "ke <dest>" / "top up <dest>")
      final dariMatch = RegExp(
        r'\bdari\s+([a-z0-9\-\s]{2,28}?)(?=\s+(?:ke|untuk|buat|sebesar|rp|\d)|$)',
      ).firstMatch(lower);
      if (dariMatch != null) {
        final clause = dariMatch.group(1)!;
        final found = _findBestWalletInText(clause, wallets);
        if (found != null) {
          source = found.wallet;
          matchedTokens.add(found.matchedAlias);
        }
      }

      final keMatch = RegExp(
        r'\b(?:ke|top\s*up|topup|top-up|isi\s+saldo)\s+([a-z0-9\-\s]{2,28}?)(?=\s+(?:dari|sebesar|rp|\d)|$)',
      ).firstMatch(lower);
      if (keMatch != null) {
        final clause = keMatch.group(1)!;
        final found = _findBestWalletInText(clause, wallets);
        if (found != null) {
          dest = found.wallet;
          matchedTokens.add(found.matchedAlias);
        }
      }

      // Handle "tarik tunai" (Bank/E-Wallet -> Cash)
      if (lower.contains('tarik tunai')) {
        dest ??= _firstWalletOfType(wallets, WalletType.cash);
        source ??= _firstWalletOfType(wallets, WalletType.bank) ??
            wallets.firstWhere((w) => w.id != dest?.id, orElse: () => wallets.first);
      }

      // Handle "setor tunai" (Cash -> Bank)
      if (lower.contains('setor tunai')) {
        source ??= _firstWalletOfType(wallets, WalletType.cash);
        dest ??= _firstWalletOfType(wallets, WalletType.bank);
      }

      // Handle Top Up when destination is e-wallet and source wasn't stated
      if (isTopUp) {
        dest ??= _firstWalletOfType(wallets, WalletType.ewallet);
        if (source == null && dest != null) {
          source = _firstWalletOfType(wallets, WalletType.cash) ??
              _firstWalletOfType(wallets, WalletType.bank) ??
              wallets.firstWhere(
                (w) => w.id != dest!.id,
                orElse: () => wallets.first,
              );
        }
      }

      // Fallback distinct wallets
      source ??= _walletById(wallets, defaultWalletId) ?? wallets.first;
      if (dest == null || dest.id == source.id) {
        final other = wallets.where((w) => w.id != source!.id).toList();
        dest = other.isNotEmpty ? other.first : null;
      }

      return _WalletSelection(
        sourceWalletId: source.id,
        destinationWalletId: dest?.id,
        matchedExplicitly: matchedTokens.isNotEmpty,
        matchedTokens: matchedTokens,
      );
    }

    // Expense or Income: find best single wallet match in entire transcript
    final found = _findBestWalletInText(lower, wallets);
    if (found != null) {
      matchedTokens.add(found.matchedAlias);
      return _WalletSelection(
        sourceWalletId: found.wallet.id,
        destinationWalletId: null,
        matchedExplicitly: true,
        matchedTokens: matchedTokens,
      );
    }

    return _WalletSelection(
      sourceWalletId: _resolveFallbackWalletId(wallets, defaultWalletId),
      destinationWalletId: null,
      matchedExplicitly: false,
      matchedTokens: const [],
    );
  }

  _WalletMatch? _findBestWalletInText(String text, List<WalletModel> wallets) {
    // 1. Exact/substring match against user's actual wallet names first
    WalletModel? bestByName;
    var bestAlias = '';
    for (final w in wallets) {
      final wName = w.name.toLowerCase().trim();
      if (wName.length >= 2 && _containsWord(text, wName)) {
        if (wName.length > bestAlias.length) {
          bestByName = w;
          bestAlias = wName;
        }
      }
    }
    if (bestByName != null) {
      return _WalletMatch(wallet: bestByName, matchedAlias: bestAlias);
    }

    // 2. Match against Indonesian wallet type aliases
    for (final entry in _walletTypeAliases.entries) {
      for (final alias in entry.value) {
        if (_containsWord(text, alias)) {
          final target = _firstWalletOfType(wallets, entry.key);
          if (target != null) {
            return _WalletMatch(wallet: target, matchedAlias: alias);
          }
        }
      }
    }
    return null;
  }

  WalletModel? _firstWalletOfType(List<WalletModel> wallets, WalletType type) {
    for (final w in wallets) {
      if (w.type == type) return w;
    }
    return null;
  }

  WalletModel? _walletById(List<WalletModel> wallets, String? id) {
    if (id == null) return null;
    for (final w in wallets) {
      if (w.id == id) return w;
    }
    return null;
  }

  String? _resolveFallbackWalletId(
    List<WalletModel> wallets,
    String? defaultWalletId,
  ) {
    if (wallets.isEmpty) return null;
    if (defaultWalletId != null &&
        wallets.any((w) => w.id == defaultWalletId)) {
      return defaultWalletId;
    }
    return wallets.first.id;
  }

  // ---------------------------------------------------------------------------
  // 4. Category Inference
  // ---------------------------------------------------------------------------

  static const Map<String, List<String>> _voiceExpenseExtraKeywords = {
    'food': [
      'sarapan',
      'makan siang',
      'makan malam',
      'jajan',
      'cemilan',
      'camilan',
      'es teh',
      'es kopi',
      'jus',
      'minuman',
      'martabak',
      'sate',
      'soto',
      'geprek',
      'padang',
      'seblak',
      'cilok',
      'grab food',
      'go food',
      'shopee food',
      'kantin',
      'angkringan',
      'bubur',
      'pecel',
      'ramen',
      'sushi',
    ],
    'transport': [
      'go ride',
      'goride',
      'gocar',
      'go car',
      'grab bike',
      'grabbike',
      'grab car',
      'grabcar',
      'angkot',
      'busway',
      'krl',
      'commuter',
      'tambal ban',
      'cuci motor',
      'cuci mobil',
      'e-toll',
      'etoll',
    ],
    'bills': [
      'kuota',
      'internet',
      'bayar kos',
      'bayar listrik',
      'bayar air',
      'tagihan',
      'cicilan',
      'pajak',
      'iuran',
      'sampah',
    ],
    'health': [
      'berobat',
      'periksa',
      'puskesmas',
      'gym',
      'skincare',
      'masker',
    ],
    'entertainment': [
      'nonton',
      'karaoke',
      'top up game',
      'mlbb',
      'valorant',
      'langganan',
      'premium',
      'billiard',
      'bowling',
      'padel',
      'futsal',
      'badminton',
    ],
    'shopping': [
      'kaos',
      'celana',
      'jaket',
      'tas',
      'helm',
      'charger',
      'casing',
      'headset',
      'kado',
      'hadiah',
      'parfum',
      'online shop',
    ],
  };

  static const Map<String, List<String>> _incomeCategoryKeywords = {
    'salary': ['gaji', 'gajian', 'honor', 'upah', 'bulanan'],
    'freelance': ['freelance', 'proyek', 'project', 'klien', 'desain', 'jasa', 'komisi'],
    'investment': ['dividen', 'investasi', 'saham', 'reksadana', 'bunga', 'profit', 'cuan'],
    'bonus': ['bonus', 'cashback', 'thr', 'hadiah', 'rejeki', 'insentif'],
  };

  String _inferCategory({
    required String lower,
    required TransactionType type,
  }) {
    if (type == TransactionType.transfer) {
      return 'other_expense';
    }

    if (type == TransactionType.income) {
      for (final entry in _incomeCategoryKeywords.entries) {
        for (final kw in entry.value) {
          if (lower.contains(kw)) return entry.key;
        }
      }
      return 'other_income';
    }

    // Score both CategoryCatalog keywords and speech-specific Indonesian phrases
    var bestId = 'other_expense';
    var bestScore = 0;

    for (final cat in CategoryCatalog.expenseCategories) {
      var score = 0;
      for (final kw in cat.keywords) {
        if (_containsWord(lower, kw)) {
          // Longer multi-word phrases (e.g. "makan siang", "grab food") get higher weight
          score += kw.contains(' ') ? 4 : 2;
        }
      }
      final extra = _voiceExpenseExtraKeywords[cat.id];
      if (extra != null) {
        for (final kw in extra) {
          if (_containsWord(lower, kw)) {
            score += kw.contains(' ') ? 5 : 2;
          }
        }
      }
      if (score > bestScore) {
        bestScore = score;
        bestId = cat.id;
      }
    }

    return bestId;
  }

  // ---------------------------------------------------------------------------
  // 5. Clean Title Extraction
  // ---------------------------------------------------------------------------

  static const Set<String> _leadingFillerWords = {
    'tadi',
    'barusan',
    'baru',
    'aja',
    'saja',
    'aku',
    'saya',
    'gue',
    'gw',
    'mau',
    'catat',
    'catetin',
    'tolong',
    'beli',
    'beliin',
    'bayar',
    'bayarin',
    'habis',
    'abis',
    'keluar',
    'keluarin',
    'pengeluaran',
    'pemasukan',
    'buat',
    'untuk',
    'sebesar',
    'senilai',
    'seharga',
    'harga',
    'harganya',
    'total',
    'dapat',
    'dapet',
    'terima',
    'diterima',
    'dibayar',
    'masuk',
    'uang',
  };

  static const Set<String> _trailingPrepositions = {
    'pakai',
    'pake',
    'lewat',
    'via',
    'dengan',
    'dari',
    'ke',
    'di',
    'masuk',
    'sebesar',
    'senilai',
    'seharga',
    'harga',
    'buat',
    'untuk',
    'rp',
    'rupiah',
  };

  String _extractCleanTitle({
    required String original,
    required _AmountMatch? amountMatch,
    required TransactionType type,
    required bool isTopUp,
    required String categoryId,
    required List<WalletModel> wallets,
    required List<String> matchedWalletTokens,
    required String? destinationWalletId,
    required String? brandHint,
  }) {
    if (type == TransactionType.transfer) {
      if (original.toLowerCase().contains('tarik tunai')) {
        return 'Tarik Tunai';
      }
      if (original.toLowerCase().contains('setor tunai')) {
        return 'Setor Tunai';
      }
      if (isTopUp) {
        if (brandHint != null && brandHint != 'E-Wallet') {
          return 'Top Up $brandHint';
        }
        final dest = _walletById(wallets, destinationWalletId);
        if (dest != null) return 'Top Up ${dest.name}';
        return 'Top Up Saldo';
      }
      final dest = _walletById(wallets, destinationWalletId);
      return dest != null ? 'Transfer ke ${dest.name}' : 'Transfer Saldo';
    }

    // Remove the exact matched amount span
    var working = original;
    if (amountMatch != null) {
      final before = working.substring(0, amountMatch.start);
      final after = working.substring(amountMatch.end);
      working = '$before $after';
    }

    // Strip wallet clauses like "pakai e-wallet", "pake tunai", "dari BCA",
    // "masuk rekening", "via OVO", or bare matched wallet alias tokens.
    for (final alias in matchedWalletTokens) {
      final escaped = RegExp.escape(alias);
      working = working.replaceAll(
        RegExp(
          '(?:\\b(?:pakai|pake|lewat|via|dengan|dari|ke|masuk|di)\\s+)?\\b$escaped\\b',
          caseSensitive: false,
        ),
        ' ',
      );
    }

    // Strip stray currency words & punctuation
    working = working
        .replaceAll(RegExp(r'\b(rp|rupiah)\b', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'[.,;:!?]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    final words = working.isEmpty ? <String>[] : working.split(' ');

    // Trim leading conversational filler words
    while (words.isNotEmpty &&
        _leadingFillerWords.contains(words.first.toLowerCase())) {
      words.removeAt(0);
    }

    // Trim trailing dangling prepositions
    while (words.isNotEmpty &&
        _trailingPrepositions.contains(words.last.toLowerCase())) {
      words.removeLast();
    }

    if (words.isEmpty) {
      return CategoryCatalog.byId(categoryId).label;
    }

    return words.map(_titleCaseWord).join(' ');
  }

  String _titleCaseWord(String word) {
    if (word.isEmpty) return word;
    final lower = word.toLowerCase();
    const upperAcronyms = {
      'bca',
      'bri',
      'bni',
      'bsi',
      'pln',
      'pdam',
      'bpjs',
      'ovo',
      'qris',
      'krl',
      'mrt',
      'bbm',
      'spbu',
      'thr',
      'atm',
    };
    if (upperAcronyms.contains(lower)) return lower.toUpperCase();
    return '${lower[0].toUpperCase()}${lower.substring(1)}';
  }

  String _formatBrandLabel(String brand) {
    return switch (brand) {
      'dana' => 'DANA',
      'gopay' => 'GoPay',
      'ovo' => 'OVO',
      'shopeepay' => 'ShopeePay',
      'linkaja' => 'LinkAja',
      'isaku' => 'i.Saku',
      _ => 'E-Wallet',
    };
  }

  bool _containsWord(String haystack, String needle) {
    final escaped = RegExp.escape(needle);
    return RegExp('(?<![a-z0-9])$escaped(?![a-z0-9])').hasMatch(haystack);
  }
}

class _SpanToken {
  const _SpanToken(this.text, this.start, this.end);
  final String text;
  final int start;
  final int end;
}

class _NumericTokenValue {
  const _NumericTokenValue({
    required this.value,
    required this.isFormattedThousand,
  });
  final double value;
  final bool isFormattedThousand;
}

class _AmountMatch {
  const _AmountMatch({
    required this.value,
    required this.start,
    required this.end,
    required this.priority,
  });
  final double value;
  final int start;
  final int end;
  final int priority;
}

class _TypeDetection {
  const _TypeDetection({
    required this.type,
    required this.isTopUp,
    this.brandHint,
  });
  final TransactionType type;
  final bool isTopUp;
  final String? brandHint;
}

class _WalletMatch {
  const _WalletMatch({required this.wallet, required this.matchedAlias});
  final WalletModel wallet;
  final String matchedAlias;
}

class _WalletSelection {
  const _WalletSelection({
    required this.sourceWalletId,
    required this.destinationWalletId,
    required this.matchedExplicitly,
    required this.matchedTokens,
  });
  final String? sourceWalletId;
  final String? destinationWalletId;
  final bool matchedExplicitly;
  final List<String> matchedTokens;
}
