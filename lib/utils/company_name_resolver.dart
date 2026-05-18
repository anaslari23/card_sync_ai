class CompanyNameResolver {
  static final _emailRx =
      RegExp(r'[\w.+\-]+\s*@\s*[\w\-]+(?:\s*\.\s*[a-zA-Z]{2,})+');
  static final _phoneRx = RegExp(r'(\+?[\d][\d\s\-().]{6,}\d)');
  static final _websiteRx = RegExp(
      r'(https?://|www\.|[a-z0-9-]+\.(?:com|in|co|org|net)\b)',
      caseSensitive: false);
  static final _postalRx = RegExp(r'\b\d{4,6}(?:[-\s]\d{4})?\b');

  static final _fieldLabelRx = RegExp(
    r'^(name|full name|contact|company|company name|designation|position|'
    r'title|role|email|e mail|mail|phone|mobile|mob|tel|website|web|'
    r'address|location|notes?)$',
    caseSensitive: false,
  );

  static final _addressRx = RegExp(
    r'\b(road|rd|street|st|lane|ln|avenue|ave|nagar|colony|sector|'
    r'phase|plot|flat|floor|block|near|opp|opposite|pin|p\.?o\.?|'
    r'post|district|village|market|marg|chowk|gali)\b',
    caseSensitive: false,
  );

  static final _designationRx = RegExp(
    r'\b(owner|proprietor|founder|director|manager|executive|engineer|'
    r'consultant|advisor|officer|head|lead|partner|associate|specialist|'
    r'ceo|cto|coo|cfo|chairman|president)\b',
    caseSensitive: false,
  );

  static final _companySignalRx = RegExp(
    r'\b(pvt|private|ltd|limited|llp|opc|inc|corp|company|co\.?|'
    r'group|industr(?:y|ies)|enterprise|enterprises|solutions?|'
    r'technolog(?:y|ies)|systems?|services?|traders?|trading|exports?|'
    r'imports?|distributors?|suppliers?|manufacturers?|wholesale|retail|'
    r'jewellers?|jewellery|medicals?|opticals?|electricals?|electronics?|'
    r'hardware|software|infotech|engineering|fabricators?|builders?|'
    r'developers?|construction|realty|motors?|automobiles?|travels?|'
    r'logistics|transport|courier|printers?|printing|advertising|'
    r'handi\w*|crafts?|kantha|batik|textiles?|garments?|fabrics?|'
    r'sarees?|silks?|boutique|fashion|bhandar|bhavan|bhawan|niketan|'
    r'mandir|kendra|udyog(?:am)?|vastra(?:laya)?|kirana|mart|bazaa?r|'
    r'depot|seva|samiti|sangh|sangam|mandal|sons|brothers|bros|'
    r'creations?|collection|collections|agency|agencies|studio|gallery|'
    r'emporium|stores?|shop)\b',
    caseSensitive: false,
  );

  static final _indianPrefixRx = RegExp(
    r'^(m/s\.?|m\s*/\s*s|shree|shri|sri|sree|maa|om|sai|jai|new|the|'
    r'bharat|india|indian)\s+',
    caseSensitive: false,
  );

  static String? resolveBestCandidate(
    Iterable<String> lines, {
    String? existingName,
    String? designation,
  }) {
    _CompanyCandidate? best;
    var index = 0;
    for (final raw in lines) {
      final text = _cleanLine(raw);
      if (text == null) {
        index++;
        continue;
      }
      final score = _scoreCompanyLine(
        text,
        index: index,
        existingName: existingName,
        designation: designation,
      );
      if (score >= 45 && (best == null || score > best.score)) {
        best = _CompanyCandidate(text, score);
      }
      index++;
    }
    return best?.text;
  }

  static bool isCompanyLike(
    String raw, {
    int index = 0,
    String? existingName,
    String? designation,
  }) {
    final text = _cleanLine(raw);
    if (text == null) return false;
    return _scoreCompanyLine(
          text,
          index: index,
          existingName: existingName,
          designation: designation,
        ) >=
        45;
  }

  static String? removeLineFromNotes(String? notes, String? lineToRemove) {
    if (notes == null || lineToRemove == null) return notes;
    final target = _fingerprint(lineToRemove);
    final kept = notes
        .split(RegExp(r'\r?\n'))
        .where((line) => _fingerprint(line) != target)
        .where((line) => line.trim().isNotEmpty)
        .toList();
    return kept.isEmpty ? null : kept.join('\n');
  }

  static String? _cleanLine(String raw) {
    final text = raw.trim();
    if (text.length < 3 || text.length > 90) return null;
    if (_fieldLabelRx.hasMatch(text)) return null;
    if (_emailRx.hasMatch(text) || _phoneRx.hasMatch(text)) return null;
    if (_websiteRx.hasMatch(text)) return null;
    if (_postalRx.hasMatch(text) || _addressRx.hasMatch(text)) return null;
    return text;
  }

  static int _scoreCompanyLine(
    String text, {
    required int index,
    String? existingName,
    String? designation,
  }) {
    final normalized = _normalize(text);
    final words =
        normalized.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty || words.length > 8) return 0;

    var score = 0;
    if (_companySignalRx.hasMatch(normalized)) score += 55;
    if (_indianPrefixRx.hasMatch(normalized)) score += 30;
    if (index <= 2) score += 18;
    if (text.contains('&') || text.contains('+')) score += 12;
    if (_isMostlyUppercaseBrand(text)) score += 18;
    if (words.length >= 2 && words.length <= 5) score += 10;
    if (existingName != null &&
        _fingerprint(existingName) == _fingerprint(text)) {
      score -= 80;
    }
    if (designation != null &&
        _fingerprint(designation) == _fingerprint(text)) {
      score -= 80;
    }
    if (_looksLikePersonName(text) && !_companySignalRx.hasMatch(normalized)) {
      score -= 35;
    }
    if (_designationRx.hasMatch(normalized) &&
        !_companySignalRx.hasMatch(normalized)) {
      score -= 35;
    }

    return score;
  }

  static bool _isMostlyUppercaseBrand(String text) {
    final upper = RegExp(r'[A-Z]').allMatches(text).length;
    final lower = RegExp(r'[a-z]').allMatches(text).length;
    return upper >= 2 && upper >= lower * 2;
  }

  static bool _looksLikePersonName(String text) {
    final cleaned = text.replaceAll(RegExp(r'[.,]'), ' ');
    final parts = cleaned
        .split(RegExp(r'\s+'))
        .where((part) => part.trim().isNotEmpty)
        .toList();
    if (parts.length < 2 || parts.length > 4) return false;
    return parts
        .every((part) => RegExp(r"^[A-Za-z][A-Za-z'\-]*$").hasMatch(part));
  }

  static String _normalize(String text) {
    return text
        .toLowerCase()
        .replaceAll('0', 'o')
        .replaceAll('1', 'l')
        .replaceAll('5', 's')
        .replaceAll(RegExp(r'[^a-z0-9&/.\s]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _fingerprint(String text) {
    return _normalize(text).replaceAll(RegExp(r'[^a-z0-9]+'), '');
  }
}

class _CompanyCandidate {
  final String text;
  final int score;

  const _CompanyCandidate(this.text, this.score);
}
