import 'dart:math';

import 'package:card_sync_ai/models/business_card_model.dart';
import 'package:card_sync_ai/models/card_source.dart';
import 'package:card_sync_ai/utils/colab_ocr_service.dart';
import 'package:card_sync_ai/utils/company_name_resolver.dart';
import 'package:card_sync_ai/utils/field_classifier.dart';
import 'package:card_sync_ai/utils/scan_logger.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// On-device business card field extractor.
/// Uses FieldClassifier (MLP) when the model is loaded, falls back to
/// spatial heuristics + regex — no API key needed.
class SmartCardParser {
  // ── Regex patterns ──────────────────────────────────────────────────────────
  // Allow optional whitespace around @ and . for OCR-garbled emails like "x @ gmail . com"
  static final _emailRx =
      RegExp(r'[\w.+\-]+\s*@\s*[\w\-]+(?:\s*\.\s*[a-zA-Z]{2,})+');
  static final _phoneRx = RegExp(r'(\+?[\d][\d\s\-().]{6,}\d)');
  static final _websiteRx =
      RegExp(r'(https?://|www\.)[^\s,]+', caseSensitive: false);
  static final _postalRx = RegExp(r'\b\d{4,6}(?:[-\s]\d{4})?\b');

  // Title prefixes
  static final _titleRx = RegExp(
      r'^(Mr\.?|Ms\.?|Mrs\.?|Dr\.?|Prof\.?|Er\.?|CA|Adv\.?)\s+',
      caseSensitive: false);

  // Field label prefixes — cards often print "Email:", "Mob:", "Website:", etc.
  // Strip these before running pattern regexes so "Email - x@y.com" → "x@y.com".
  static final _labelPrefixRx = RegExp(
    r'^(?:name|full\s*name|person|contact|'
    r'company|organisation|organization|firm|business|'
    r'designation|position|title|role|'
    r'e[-\s]?mail|email|mail|'
    r'phone|ph|tel|telephone|mobile|mob|cell|office|off|fax|dir|'
    r'website|web|site|url|'
    r'address|add|addr|location|loc)'
    r'\s*[-:–|#.]\s*',
    caseSensitive: false,
  );

  static String _stripLabel(String text) {
    final stripped = text.replaceFirst(_labelPrefixRx, '').trim();
    return stripped.isEmpty ? text : stripped;
  }

  // Designation keywords (sorted roughly by priority)
  static const _designationKeywords = [
    'chief executive',
    'chief operating',
    'chief financial',
    'chief technology',
    'chief marketing',
    'chief product',
    'ceo',
    'cto',
    'coo',
    'cfo',
    'cmo',
    'cpo',
    'managing director',
    'executive director',
    'general manager',
    'vice president',
    'vp ',
    ' vp',
    'president',
    'chairm',
    'founder',
    'co-founder',
    'cofounder',
    'owner',
    'proprietor',
    'partner',
    'principal',
    'director',
    'manager',
    'head of',
    'lead',
    'senior',
    'junior',
    'associate',
    'engineer',
    'developer',
    'architect',
    'programmer',
    'designer',
    'creative',
    'analyst',
    'consultant',
    'advisor',
    'specialist',
    'officer',
    'executive',
    'representative',
    'coordinator',
    'supervisor',
    'intern',
    'trainee',
  ];

  // Company indicators
  static const _companySuffixes = [
    'ltd', 'limited', 'inc', 'incorporated', 'corp', 'corporation',
    'llc', 'llp', 'plc', 'pvt', 'private',
    'group', 'holdings', 'ventures', 'enterprise', 'enterprises',
    'solution', 'solutions', 'technology', 'technologies', 'tech', 'systems',
    'service', 'services', 'consulting', 'consultancy',
    'agency', 'agencies', 'studio', 'labs', 'lab',
    'foundation', 'institute', 'association', 'society',
    'co.', '& co', 'partners', 'sons', 'brothers', 'bros',
    'advocates', 'chartered', 'trust', 'opc',
    // Trade / retail / craft businesses
    'handicraft', 'handicrafts', 'arts', 'crafts', 'gallery',
    'emporium', 'boutique', 'textile', 'textiles', 'garment', 'garments',
    'fabric', 'fabrics', 'silk', 'silks', 'saree', 'sarees',
    'industries', 'industry', 'traders', 'trading', 'exports', 'imports',
    'manufacturer', 'manufacturers', 'wholesale', 'wholesalers',
    'retail', 'distributors', 'suppliers', 'store', 'stores', 'shop',
    // Common Indian establishment words
    'bhandar', 'bhavan', 'bhawan', 'niketan', 'mandir', 'kendra',
    'udyog', 'udyogam', 'vastra', 'vastralaya', 'alayam', 'ghar',
    'grah', 'kirana', 'mart', 'bazaar', 'bazar', 'depot', 'seva',
    'samiti', 'sangh', 'sangam', 'mandal',
  ];

  static final _businessCategoryRx = RegExp(
    r'\b(jewellers?|jewelry|jewellery|motors?|automobiles?|auto|'
    r'electricals?|electronics?|hardware|software|infotech|'
    r'interiors?|decor|furniture|kitchen|marbles?|granites?|'
    r'ceramics?|tiles?|paints?|chemicals?|pharma|medical|'
    r'hospital|clinic|dental|diagnostic|laborator(?:y|ies)|'
    r'restaurants?|cafe|foods?|sweets?|bakery|hotel|resort|'
    r'travels?|tours?|logistics|transport|cargo|courier|'
    r'packaging|printers?|printing|advertising|media|academy|'
    r'school|college|classes|coaching|finance|capital|realty|'
    r'real\s+estate|construction|builders?|developers?|'
    r'machinery|tools?|engineering|fabricators?|metal|steel|'
    r'plastics?|polymers?|agro|farms?|dairy|fashion|salon|spa|'
    r'chemist|pharmacy|medicals?|opticals?|stationers?|stationery|'
    r'plywood|sanitary|sanitation|bathware|glass|aluminium|aluminum|'
    r'pipes?|cement|ply|timber|welding|works?|foundry|'
    r'handi\w*|crafts?|kantha|batik|boutique|tailors?|'
    r'sarees?|silks?|vastra(?:laya)?|bhandar|bhavan|bhawan|'
    r'niketan|mandir|kendra|udyog(?:am)?|kirana|mart|bazaa?r|'
    r'depot|seva|samiti|sangh|sangam|mandal)\b',
    caseSensitive: false,
  );

  static final _indianCompanyPrefixRx = RegExp(
    r'^(?:m/s\.?|m\s*/\s*s|shree|shri|sri|sree|maa|om|sai|'
    r'jai|new|the|bharat|india|indian)\s+',
    caseSensitive: false,
  );

  // Address-specific keywords — lines that contain these are real addresses, not taglines
  static final _addressKeywordsRx = RegExp(
    r'\b(road|rd|street|st|lane|ln|avenue|ave|nagar|colony|sector|'
    r'phase|plot|flat|floor|block|near|opp|opposite|behind|beside|'
    r'district|taluk|tehsil|mandal|village|town|city|state|'
    r'pin|p\.o|post|area|main|cross|layout|building|complex|'
    r'market|bazaar|marg|chowk|circle|mohalla|gali)\b',
    caseSensitive: false,
  );

  static final _secondaryAddressLabelRx = RegExp(
    r'\b(show\s*room|showroom|head\s*office|headoffice|branch|'
    r'factory|warehouse|godown|registered\s*office|regd\.?\s*office|'
    r'corporate\s*office|office\s*\d+|showroom\s*\d+)\b',
    caseSensitive: false,
  );

  static const _countryNames = [
    'india',
    'usa',
    'united states',
    'uk',
    'united kingdom',
    'australia',
    'canada',
    'germany',
    'france',
    'singapore',
    'uae',
    'dubai',
    'china',
    'japan',
    'pakistan',
    'bangladesh',
    'sri lanka',
    'nepal',
    'malaysia',
    'indonesia',
    'philippines',
  ];

  // ── Public entry point ─────────────────────────────────────────────────────

  /// Parse a business card from ML Kit [RecognizedText] (includes bounding boxes).
  ///
  /// [imageSize] — pixel dimensions of the image that was passed to ML Kit.
  /// Required for the MLP classifier path; heuristic fallback works without it.
  static BusinessCardModel parse(
    RecognizedText recognized, {
    Size? imageSize,
    String? imageBase64,
    CardSource source = CardSource.camera,
  }) {
    final blocks = recognized.blocks;
    if (blocks.isEmpty) {
      return BusinessCardModel(source: source, image: imageBase64);
    }

    final lineEntries = <({TextLine line, int order})>[];
    var order = 0;
    for (final block in blocks) {
      for (final line in block.lines) {
        if (line.text.trim().isNotEmpty) {
          lineEntries.add((line: line, order: order++));
        }
      }
    }

    final clf = FieldClassifier.instance;
    final imgW = imageSize?.width ?? 1.0;
    final imgH = imageSize?.height ?? 1.0;
    final maxLineH = lineEntries.isEmpty
        ? 1.0
        : lineEntries.map((e) => e.line.boundingBox.height).fold(0.0, max);

    final rawCandidates = <_LineCandidate>[];
    if (clf != null && imageSize != null) {
      ScanLogger.instance.success(
          'Parser',
          'MLP active — classifying ${lineEntries.length} lines  '
              'imageSize=${imageSize.width.toInt()}×${imageSize.height.toInt()}');
      for (final entry in lineEntries) {
        final line = entry.line;
        final box = line.boundingBox;
        final ncy = box.center.dy / imgH;
        final raw = line.text.trim();
        final t = _stripLabel(raw);
        final normalizedH = box.height / imgH;
        final features = extractBlockFeatures(
          text: t,
          cx: box.center.dx / imgW,
          cy: ncy,
          w: box.width / imgW,
          h: normalizedH,
          maxHOnCard: maxLineH / imgH,
        );
        rawCandidates.add(_LineCandidate(
          rawText: raw,
          text: t,
          order: entry.order,
          normalizedCx: box.center.dx / imgW,
          normalizedCy: ncy,
          normalizedWidth: box.width / imgW,
          normalizedHeight: normalizedH,
          prominence: maxLineH <= 0 ? 0 : box.height / maxLineH,
          labelHint: clf.predict(features, textHint: t),
        ));
      }
    } else {
      ScanLogger.instance.warn(
          'Parser',
          'Heuristic fallback — clf=${clf != null} imageSize=${imageSize != null}  '
              '${lineEntries.length} lines');
      for (final entry in lineEntries) {
        final line = entry.line;
        final box = line.boundingBox;
        rawCandidates.add(_LineCandidate(
          rawText: line.text.trim(),
          text: _stripLabel(line.text.trim()),
          order: entry.order,
          normalizedCx: box.center.dx / imgW,
          normalizedCy: line.boundingBox.center.dy / imgH,
          normalizedWidth: box.width / imgW,
          normalizedHeight: box.height / imgH,
        ));
      }
    }

    final candidates = _OcrDocument.fromCandidates(rawCandidates)
        .contextualCandidates(logPrefix: 'SmartCardParser');
    return _buildCardFromCandidates(
      candidates,
      imageBase64: imageBase64,
      source: source,
      logPrefix: 'SmartCardParser',
    );
  }

  @visibleForTesting
  static BusinessCardModel parseTextLinesForTest(List<String> lines) {
    return _buildCardFromCandidates(
      _OcrDocument.fromCandidates(
        [
          for (int i = 0; i < lines.length; i++)
            if (lines[i].trim().isNotEmpty)
              _LineCandidate(
                rawText: lines[i].trim(),
                text: _stripLabel(lines[i].trim()),
                order: i,
                normalizedCx: 0.5,
                normalizedCy: lines.length <= 1 ? 0.5 : i / (lines.length - 1),
                normalizedWidth: 0.8,
                normalizedHeight: lines.isEmpty ? 1.0 : 1 / lines.length,
                prominence: i == 0 ? 1.0 : 0.55,
              ),
        ],
      ).contextualCandidates(logPrefix: 'SmartCardParser/Test'),
      source: CardSource.camera,
      logPrefix: 'SmartCardParser/Test',
    );
  }

  @visibleForTesting
  static BusinessCardModel parsePositionedTextLinesForTest(
    List<({String text, double cx, double cy, double width, double height})>
        lines,
  ) {
    final maxHeight =
        lines.isEmpty ? 1.0 : lines.map((line) => line.height).reduce(max);
    return _buildCardFromCandidates(
      _OcrDocument.fromCandidates(
        [
          for (int i = 0; i < lines.length; i++)
            if (lines[i].text.trim().isNotEmpty)
              _LineCandidate(
                rawText: lines[i].text.trim(),
                text: _stripLabel(lines[i].text.trim()),
                order: i,
                normalizedCx: lines[i].cx,
                normalizedCy: lines[i].cy,
                normalizedWidth: lines[i].width,
                normalizedHeight: lines[i].height,
                prominence: maxHeight <= 0 ? 0.5 : lines[i].height / maxHeight,
              ),
        ],
      ).contextualCandidates(logPrefix: 'SmartCardParser/Test'),
      source: CardSource.camera,
      logPrefix: 'SmartCardParser/Test',
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  static bool _isDesignation(String lower) {
    return _designationKeywords.any((kw) => lower.contains(kw));
  }

  static bool _isCompany(String lower, List<String> lines) {
    return _hasCompanyIndicator(lower);
  }

  static bool _hasCompanyIndicator(String lower) {
    final normalized = _normalizeCompanySignal(lower);
    return _companySuffixes.any((s) => normalized.contains(s)) ||
        _businessCategoryRx.hasMatch(normalized) ||
        _indianCompanyPrefixRx.hasMatch(normalized);
  }

  static String _normalizeCompanySignal(String text) {
    return text
        .toLowerCase()
        .replaceAll('0', 'o')
        .replaceAll('1', 'l')
        .replaceAll('5', 's')
        .replaceAll(RegExp(r'[^a-z0-9&/.\s]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static bool _looksLikeCompanyCandidate(
    _LineCandidate candidate,
    List<_LineCandidate> candidates,
  ) {
    final text = candidate.text.trim();
    if (text.length < 3 || text.length > 80) return false;
    if (_standaloneContextLabel(candidate.rawText) != null) return false;
    if (_hasContactPattern(text)) return false;
    if (_isAddressLine(text)) return false;

    final lower = text.toLowerCase();
    if (_hasCompanyIndicator(lower)) return true;
    if (_isLikelyDesignation(text)) return false;

    final words =
        text.split(RegExp(r'\s+')).where((word) => word.isNotEmpty).toList();
    if (words.isEmpty || words.length > 6) return false;
    final looksPerson = _looksLikePersonName(text);

    final hasLetter = RegExp(r'[A-Za-z]').hasMatch(text);
    if (!hasLetter) return false;
    final uppercaseLetters = RegExp(r'[A-Z]').allMatches(text).length;
    final lowercaseLetters = RegExp(r'[a-z]').allMatches(text).length;
    final isMostlyUppercase =
        uppercaseLetters >= 2 && uppercaseLetters >= lowercaseLetters * 2;
    final hasBrandPunctuation = RegExp(r'[&+@]').hasMatch(text);
    final earlyOnCard = candidate.order <= 2 || candidate.normalizedCy <= 0.35;
    final visuallyProminent = candidate.prominence >= 0.82 ||
        (candidate.normalizedHeight >= 0.075 && candidate.normalizedCy <= 0.45);
    final nearbyPerson = candidates
        .where((other) =>
            other.order > candidate.order && other.order <= candidate.order + 3)
        .any((other) => _looksLikePersonName(other.text));
    final nearbyDesignation = candidates
        .where((other) =>
            other.order > candidate.order && other.order <= candidate.order + 3)
        .any((other) => _isLikelyDesignation(other.text));
    final nextContentLine = candidates
        .where((other) =>
            other.order > candidate.order && !_hasContactPattern(other.text))
        .cast<_LineCandidate?>()
        .firstWhere((other) => other != null, orElse: () => null);
    final followedByPerson =
        nextContentLine != null && _looksLikePersonName(nextContentLine.text);

    if (earlyOnCard &&
        (isMostlyUppercase ||
            visuallyProminent ||
            hasBrandPunctuation ||
            nearbyPerson ||
            nearbyDesignation) &&
        (!looksPerson ||
            isMostlyUppercase ||
            hasBrandPunctuation ||
            (visuallyProminent && followedByPerson && nearbyDesignation)) &&
        !_isTagline(text, candidate.normalizedCy)) {
      return true;
    }

    return false;
  }

  /// Returns true when a line classified as 'address' is actually a tagline/slogan.
  /// Taglines: no digits, no address-specific keywords, descriptive phrase.
  static bool _isTagline(String text, double normalizedCy) {
    if (_postalRx.hasMatch(text)) return false; // has postal code → address
    if (RegExp(r'\d').hasMatch(text)) {
      return false; // has digits → likely address
    }
    if (_addressKeywordsRx.hasMatch(text)) return false; // has address keywords
    // Taglines tend to be multi-word phrases in the top 60% of the card
    final words = text.trim().split(RegExp(r'\s+'));
    return words.length >= 3 && normalizedCy < 0.65;
  }

  static bool _isLikelyPhone(String s) {
    final digits = s.replaceAll(RegExp(r'\D'), '');
    return digits.length >= 7 && digits.length <= 15;
  }

  /// Attach a label (mobile/office/plain) to the raw phone string.
  static String _labelledPhone(
    String lineText,
    String phone, {
    _ContextHint? contextHint,
  }) {
    if (contextHint == _ContextHint.mobile) {
      return 'mobile|$phone';
    }
    if (contextHint == _ContextHint.office) {
      return 'office|$phone';
    }
    final lower = lineText.toLowerCase();
    if (lower.contains('mob') ||
        lower.contains('cell') ||
        lower.contains('m:')) {
      return 'mobile|$phone';
    }
    if (lower.contains('off') ||
        lower.contains('tel') ||
        lower.contains('dir') ||
        lower.contains('fax') ||
        lower.contains('t:') ||
        lower.contains('o:')) {
      return 'office|$phone';
    }
    return 'plain|$phone';
  }

  static _LabelledPhone _parseLabel(String s) {
    final parts = s.split('|');
    return _LabelledPhone(parts[0], parts.length > 1 ? parts[1] : s);
  }

  static String _cleanWebsite(String raw) {
    // Remove trailing punctuation
    return raw.replaceAll(RegExp(r'[,;.]+$'), '');
  }

  static Map<String, String?> _splitName(String raw) {
    // Strip title prefix
    String? title;
    String rest = raw.trim();
    final titleMatch = _titleRx.firstMatch(rest);
    if (titleMatch != null) {
      title = titleMatch.group(1);
      rest = rest.substring(titleMatch.end).trim();
    }

    final parts =
        rest.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();

    return {
      'title': title,
      'first': parts.isNotEmpty ? parts.first : null,
      'middle': parts.length == 3 ? parts[1] : null,
      'last': parts.length >= 2 ? parts.last : null,
    };
  }

  static BusinessCardModel _buildCardFromCandidates(
    List<_LineCandidate> inputCandidates, {
    String? imageBase64,
    required CardSource source,
    required String logPrefix,
  }) {
    final candidates = _dedupeCandidates(inputCandidates);
    final contextHints = _contextHints(candidates);
    final secondaryAddressContextOrders =
        _secondaryAddressContextOrders(candidates);
    final consumed = <int>{};
    final notes = <String>[];
    final rawPhones = <String>[];
    final extraOwnerNames = <String>[];
    final addressParts = <String>[];

    String? email;
    String? website;
    String? rawName;
    String? designation;
    String? company;
    String? city;
    String? state;
    String? postalCode;
    String? country;

    void addNote(String text) {
      final cleaned = text.trim();
      if (cleaned.isEmpty) return;
      if (_isStandaloneFieldLabel(cleaned)) return;
      if (!notes.contains(cleaned)) notes.add(cleaned);
    }

    void consume(_LineCandidate candidate) {
      consumed.add(candidate.order);
    }

    void assignPhone(String labelledPhone) {
      if (rawPhones.length < 3) {
        rawPhones.add(labelledPhone);
      } else {
        addNote(_parseLabel(labelledPhone).number);
      }
    }

    for (final candidate in candidates) {
      final hint = contextHints[candidate.order];
      if (hint == null || !hint.isStandaloneLabel) continue;
      if (hint == _ContextHint.secondaryAddressLabel) {
        addNote(candidate.rawText);
      }
      consume(candidate);
    }

    for (final candidate in candidates) {
      if (consumed.contains(candidate.order)) continue;
      final text = candidate.text;
      final contextHint = contextHints[candidate.order];
      var matched = false;

      final emailMatches = _emailRx.allMatches(text).toList();
      if (emailMatches.isNotEmpty) {
        for (final match in emailMatches) {
          final value = match.group(0)!.replaceAll(RegExp(r'\s+'), '');
          if (email == null) {
            email = value;
          } else if (email != value) {
            addNote(value);
          }
        }
        matched = true;
      }

      final websiteMatches = _websiteRx.allMatches(text).toList();
      if (websiteMatches.isNotEmpty) {
        for (final match in websiteMatches) {
          final value = _cleanWebsite(match.group(0)!);
          if (website == null) {
            website = value;
          } else if (website != value) {
            addNote(value);
          }
        }
        matched = true;
      }

      for (final match in _phoneRx.allMatches(text)) {
        final phone = match.group(0)!.trim();
        if (!_isLikelyPhone(phone)) continue;
        if (!rawPhones.any((p) => _parseLabel(p).number == phone)) {
          assignPhone(_labelledPhone(
            candidate.rawText,
            phone,
            contextHint: contextHint,
          ));
          matched = true;
        }
      }

      if (matched) consume(candidate);
    }

    for (final candidate in candidates) {
      if (consumed.contains(candidate.order)) continue;
      final text = candidate.text;
      final label = _classifierLabelForContext(
            contextHints[candidate.order],
          ) ??
          candidate.labelHint;
      var assigned = false;

      if (contextHints[candidate.order] == _ContextHint.secondaryAddress) {
        _assignAddressLine(
          text,
          rawText: candidate.rawText,
          forceNote: true,
          normalizedCy: candidate.normalizedCy,
          addressParts: addressParts,
          setCountry: (value) => country ??= value,
          setPostalCode: (value) => postalCode ??= value,
          addNote: addNote,
        );
        assigned = true;
      } else if (_looksLikeCompanyCandidate(candidate, candidates)) {
        if (company == null) {
          company = text;
        } else if (company != text) {
          addNote(text);
        }
        if (label != null && label != 'company') {
          ScanLogger.instance.warn('Parser',
              'Reclassified "$text": $label→company (business context match)');
        }
        assigned = true;
      } else if (label == 'name') {
        final personNames = _personNamesFromLine(text);
        if (personNames.isNotEmpty) {
          for (final personName in personNames) {
            if (rawName == null) {
              rawName = personName;
            } else if (personName.toLowerCase() != rawName.toLowerCase()) {
              extraOwnerNames.add(personName);
            }
          }
        } else if (rawName == null) {
          rawName = text;
        } else {
          addNote(text);
        }
        assigned = true;
      } else if (label == 'company') {
        if (company == null) {
          company = text;
        } else if (company != text) {
          addNote(text);
        }
        assigned = true;
      } else if (label == 'designation') {
        if (!_isLikelyDesignation(text)) {
          addNote(text);
        } else if (designation == null) {
          designation = text;
        } else if (designation != text) {
          addNote(text);
        }
        assigned = true;
      } else if (label == 'address') {
        _assignAddressLine(
          text,
          rawText: candidate.rawText,
          forceNote: secondaryAddressContextOrders.contains(candidate.order),
          normalizedCy: candidate.normalizedCy,
          addressParts: addressParts,
          setCountry: (value) => country ??= value,
          setPostalCode: (value) => postalCode ??= value,
          addNote: addNote,
        );
        assigned = true;
      }

      if (assigned) consume(candidate);
    }

    for (final candidate in candidates) {
      if (consumed.contains(candidate.order)) continue;
      final text = candidate.text;

      if (secondaryAddressContextOrders.contains(candidate.order) &&
          !_hasContactPattern(text)) {
        addNote(candidate.rawText.trim().isEmpty ? text : candidate.rawText);
        consume(candidate);
        continue;
      }

      if (designation == null && _isLikelyDesignation(text)) {
        designation = text;
        consume(candidate);
        continue;
      }

      if (company == null &&
          _looksLikeCompanyCandidate(candidate, candidates)) {
        company = text;
        consume(candidate);
        continue;
      }

      final personNames = _personNamesFromLine(text);
      if (personNames.isNotEmpty) {
        for (final personName in personNames) {
          if (rawName == null) {
            rawName = personName;
          } else if (personName.toLowerCase() != rawName.toLowerCase()) {
            extraOwnerNames.add(personName);
          }
        }
        consume(candidate);
        continue;
      }

      if (_isAddressLine(text)) {
        _assignAddressLine(
          text,
          rawText: candidate.rawText,
          forceNote: secondaryAddressContextOrders.contains(candidate.order),
          normalizedCy: candidate.normalizedCy,
          addressParts: addressParts,
          setCountry: (value) => country ??= value,
          setPostalCode: (value) => postalCode ??= value,
          addNote: addNote,
        );
        consume(candidate);
      }
    }

    for (final candidate in candidates) {
      if (!consumed.contains(candidate.order)) {
        addNote(candidate.text);
      }
    }

    final resolvedCompany = CompanyNameResolver.resolveBestCandidate(
      [
        for (final candidate in candidates) candidate.text,
        ...notes,
      ],
      existingName: rawName,
      designation: designation,
    );
    if (company == null) {
      company = resolvedCompany;
    } else if (resolvedCompany != null &&
        resolvedCompany.toLowerCase() != company.toLowerCase() &&
        !CompanyNameResolver.isCompanyLike(
          company,
          existingName: rawName,
          designation: designation,
        )) {
      addNote(company);
      company = resolvedCompany;
    }
    if (company != null) {
      notes.removeWhere((note) =>
          CompanyNameResolver.removeLineFromNotes(note, company) == null);
    }

    final parsedName =
        rawName == null ? <String, String?>{} : _splitName(rawName);
    final coOwners = <String>[];
    for (final owner in extraOwnerNames) {
      final text = owner.trim();
      if (text.isEmpty) continue;
      if (rawName != null && text.toLowerCase() == rawName.toLowerCase()) {
        continue;
      }
      if (!coOwners
          .any((existing) => existing.toLowerCase() == text.toLowerCase())) {
        coOwners.add(text);
      }
    }
    final phones = rawPhones.map(_parseLabel).toList();
    String? primaryPhone, mobilePhone, officePhone;
    for (final phone in phones) {
      if (phone.label == 'mobile' && mobilePhone == null) {
        mobilePhone = phone.number;
      } else if (phone.label == 'office' && officePhone == null) {
        officePhone = phone.number;
      } else if (primaryPhone == null) {
        primaryPhone = phone.number;
      } else if (mobilePhone == null) {
        mobilePhone = phone.number;
      } else if (officePhone == null) {
        officePhone = phone.number;
      } else {
        addNote(phone.number);
      }
    }

    final cleanAddress = addressParts
        .where((line) => line != city && line != state && line != country)
        .toSet()
        .join(', ');

    debugPrint('[$logPrefix] name=$rawName company=$company '
        'designation=$designation email=$email phones=$rawPhones');
    ScanLogger.instance.info('Parser',
        'Phones → primary:$primaryPhone  mobile:$mobilePhone  office:$officePhone');

    return BusinessCardModel(
      image: imageBase64,
      title: parsedName['title'],
      firstName: parsedName['first'],
      middleName: parsedName['middle'],
      lastName: parsedName['last'],
      coOwners: coOwners,
      primaryPhone: primaryPhone,
      mobilePhone: mobilePhone,
      officePhone: officePhone,
      email: email,
      companyName: company,
      position: designation,
      website: website,
      street: cleanAddress.isEmpty ? null : cleanAddress,
      city: city,
      state: state,
      postalCode: postalCode,
      country: country,
      notes: notes.isEmpty ? null : notes.join('\n'),
      source: source,
    );
  }

  static List<_LineCandidate> _dedupeCandidates(
      List<_LineCandidate> candidates) {
    final seen = <String>{};
    final result = <_LineCandidate>[];
    for (final candidate in candidates) {
      final key = candidate.text.toLowerCase();
      if (seen.add(key)) result.add(candidate);
    }
    result.sort((a, b) => a.order.compareTo(b.order));
    return result;
  }

  static void _assignAddressLine(
    String text, {
    required String rawText,
    required bool forceNote,
    required double normalizedCy,
    required List<String> addressParts,
    required void Function(String value) setCountry,
    required void Function(String value) setPostalCode,
    required void Function(String value) addNote,
  }) {
    if (_isTagline(text, normalizedCy)) {
      addNote(text);
      ScanLogger.instance.warn('Parser',
          'Skipped tagline: "$text" (cy=${normalizedCy.toStringAsFixed(2)})');
      return;
    }

    if (forceNote ||
        _isSecondaryAddressLine(rawText) ||
        addressParts.isNotEmpty) {
      final noteText = rawText.trim().isEmpty ? text : rawText.trim();
      addNote(noteText);
      return;
    }

    final lower = text.toLowerCase();
    if (_countryNames.any((country) => lower.contains(country))) {
      setCountry(text);
      return;
    }
    if (_postalRx.hasMatch(text)) {
      setPostalCode(_postalRx.firstMatch(text)!.group(0)!);
    }
    addressParts.add(text);
  }

  static bool _isAddressLine(String text) {
    final lower = text.toLowerCase();
    return _addressKeywordsRx.hasMatch(text) ||
        _secondaryAddressLabelRx.hasMatch(text) ||
        _postalRx.hasMatch(text) ||
        _countryNames.any((country) => lower.contains(country));
  }

  static bool _isSecondaryAddressLine(String text) {
    if (_hasContactPattern(text)) return false;
    return _secondaryAddressLabelRx.hasMatch(text);
  }

  static Map<int, _ContextHint> _contextHints(List<_LineCandidate> candidates) {
    final hints = <int, _ContextHint>{};
    for (var i = 0; i < candidates.length; i++) {
      final labelHint = _standaloneContextLabel(candidates[i].rawText);
      if (labelHint == null) continue;

      hints[candidates[i].order] = labelHint.asStandaloneLabel;
      if (i + 1 >= candidates.length) continue;

      final next = candidates[i + 1];
      if (_standaloneContextLabel(next.rawText) != null) continue;
      hints.putIfAbsent(next.order, () => labelHint);
    }
    return hints;
  }

  static _ContextHint? _standaloneContextLabel(String rawText) {
    final separatorMatch = RegExp(r'[:\-–|#.]').firstMatch(rawText);
    if (separatorMatch != null &&
        rawText.substring(separatorMatch.end).trim().isNotEmpty) {
      return null;
    }

    if (_hasContactPattern(rawText)) return null;

    final normalized = rawText
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9 ]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (normalized.isEmpty) return null;
    if (_secondaryAddressLabelRx.hasMatch(normalized)) {
      return _ContextHint.secondaryAddress;
    }
    switch (normalized) {
      case 'name':
      case 'full name':
      case 'contact person':
      case 'contact name':
        return _ContextHint.name;
      case 'company':
      case 'company name':
      case 'organisation':
      case 'organization':
      case 'firm':
      case 'business':
        return _ContextHint.company;
      case 'designation':
      case 'position':
      case 'job title':
      case 'title':
      case 'role':
        return _ContextHint.designation;
      case 'email':
      case 'e mail':
      case 'mail':
        return _ContextHint.email;
      case 'mobile':
      case 'mob':
      case 'cell':
      case 'cell phone':
        return _ContextHint.mobile;
      case 'phone':
      case 'telephone':
      case 'tel':
      case 'office':
      case 'office phone':
      case 'fax':
        return _ContextHint.office;
      case 'website':
      case 'web':
      case 'url':
      case 'site':
        return _ContextHint.website;
      case 'address':
      case 'add':
      case 'addr':
      case 'location':
        return _ContextHint.address;
      default:
        return null;
    }
  }

  static bool _isStandaloneFieldLabel(String text) {
    final labelHint = _standaloneContextLabel(text);
    return labelHint != null && labelHint != _ContextHint.secondaryAddress;
  }

  static String? _classifierLabelForContext(_ContextHint? hint) {
    switch (hint) {
      case _ContextHint.name:
        return 'name';
      case _ContextHint.nameLabel:
        return 'name';
      case _ContextHint.company:
        return 'company';
      case _ContextHint.companyLabel:
        return 'company';
      case _ContextHint.designation:
        return 'designation';
      case _ContextHint.designationLabel:
        return 'designation';
      case _ContextHint.address:
        return 'address';
      case _ContextHint.addressLabel:
        return 'address';
      case _ContextHint.email:
      case _ContextHint.emailLabel:
      case _ContextHint.mobile:
      case _ContextHint.mobileLabel:
      case _ContextHint.office:
      case _ContextHint.officeLabel:
      case _ContextHint.website:
      case _ContextHint.websiteLabel:
      case _ContextHint.secondaryAddress:
      case _ContextHint.secondaryAddressLabel:
      case null:
        return null;
    }
  }

  static Set<int> _secondaryAddressContextOrders(
      List<_LineCandidate> candidates) {
    final orders = <int>{};
    for (var i = 0; i < candidates.length; i++) {
      final candidate = candidates[i];
      if (!_isSecondaryAddressLine(candidate.rawText) &&
          !_isSecondaryAddressLine(candidate.text)) {
        continue;
      }

      orders.add(candidate.order);

      if (i + 1 >= candidates.length) continue;
      final next = candidates[i + 1];
      if (_hasContactPattern(next.text) ||
          _looksLikePersonName(next.text) ||
          _isLikelyDesignation(next.text)) {
        continue;
      }
      orders.add(next.order);
    }
    return orders;
  }

  static bool _hasContactPattern(String text) {
    return _emailRx.hasMatch(text) ||
        _websiteRx.hasMatch(text) ||
        _phoneRx
            .allMatches(text)
            .any((match) => _isLikelyPhone(match.group(0)!));
  }

  static bool _looksLikePersonName(String text) {
    final lower = text.toLowerCase();
    if (text.length < 3 || text.length > 60) return false;
    if (RegExp(r'\d').hasMatch(text)) return false;
    if (_emailRx.hasMatch(text) || _websiteRx.hasMatch(text)) return false;
    if (_isDesignation(lower) || _isCompany(lower, [text])) return false;
    if (_isAddressLine(text)) return false;

    final cleaned = text.replaceAll(RegExp(r'[.,]'), ' ');
    final parts = cleaned
        .split(RegExp(r'\s+'))
        .where((part) => part.trim().isNotEmpty)
        .toList();
    if (parts.length < 2 || parts.length > 4) return false;
    return parts
        .every((part) => RegExp(r"^[A-Za-z][A-Za-z'\-]*$").hasMatch(part));
  }

  static List<String> _personNamesFromLine(String text) {
    return text
        .split(RegExp(r'\s*(?:\||/|&|\band\b)\s*', caseSensitive: false))
        .map((part) => part.trim())
        .where((part) => _looksLikePersonName(part))
        .toList();
  }

  static bool _isLikelyDesignation(String text) {
    final lower = text.toLowerCase();
    if (!_isDesignation(lower)) return false;
    final words = lower.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    if (words.length > 5) return false;
    if (RegExp(r'\b(for|with|since|trusted|quality|service|services)\b')
        .hasMatch(lower)) {
      return false;
    }
    return true;
  }

  // ── PaddleOCR entry point ──────────────────────────────────────────────────

  /// Parse a business card from a [ColabOcrResult] (PaddleOCR output).
  ///
  /// Advantages over the ML Kit path:
  /// - Bounding boxes are accurate (no camera-rotation guessing)
  /// - Font size is reliable (box height reflects actual rendered size)
  /// - Spatial relationships are trustworthy (perspective corrected image)
  static BusinessCardModel parseFromColabResult(
    ColabOcrResult result, {
    String? imageBase64,
    CardSource source = CardSource.camera,
  }) {
    if (!result.success || result.words.isEmpty) {
      return BusinessCardModel(source: source, image: imageBase64);
    }

    final words = result.sortedWords; // top-to-bottom, left-to-right
    final clf = FieldClassifier.instance;
    final candidates = <_LineCandidate>[];

    if (clf != null && result.imageWidth > 0 && result.imageHeight > 0) {
      final iw = result.imageWidth.toDouble();
      final ih = result.imageHeight.toDouble();
      final maxH =
          words.isEmpty ? 1.0 : words.map((word) => word.height).fold(0.0, max);

      for (int i = 0; i < words.length; i++) {
        final w = words[i];
        final raw = w.text.trim();
        if (raw.isEmpty) continue;
        final br = w.boundingRect;
        final text = _stripLabel(raw);
        final features = extractBlockFeatures(
          text: text,
          cx: w.centerX / iw,
          cy: w.centerY / ih,
          w: br.width / iw,
          h: br.height / ih,
          maxHOnCard: maxH / ih,
        );
        candidates.add(_LineCandidate(
          rawText: raw,
          text: text,
          order: i,
          normalizedCx: w.centerX / iw,
          normalizedCy: w.centerY / ih,
          normalizedWidth: br.width / iw,
          normalizedHeight: br.height / ih,
          prominence: maxH <= 0 ? 0 : w.height / maxH,
          labelHint: clf.predict(features, textHint: text),
        ));
      }
    } else {
      for (int i = 0; i < words.length; i++) {
        final raw = words[i].text.trim();
        if (raw.isEmpty) continue;
        candidates.add(_LineCandidate(
          rawText: raw,
          text: _stripLabel(raw),
          order: i,
          normalizedCx: result.imageWidth > 0
              ? words[i].centerX / result.imageWidth
              : 0.5,
          normalizedCy: result.imageHeight > 0
              ? words[i].centerY / result.imageHeight
              : 0.5,
          normalizedWidth: result.imageWidth > 0
              ? words[i].boundingRect.width / result.imageWidth
              : 0.8,
          normalizedHeight: result.imageHeight > 0
              ? words[i].boundingRect.height / result.imageHeight
              : 0.1,
          prominence: 0.55,
        ));
      }
    }

    final contextualCandidates = _OcrDocument.fromCandidates(candidates)
        .contextualCandidates(logPrefix: 'SmartCardParser/Paddle');
    return _buildCardFromCandidates(
      contextualCandidates,
      imageBase64: imageBase64,
      source: source,
      logPrefix: 'SmartCardParser/Paddle',
    );
  }
}

class _LabelledPhone {
  final String label;
  final String number;
  _LabelledPhone(this.label, this.number);
}

class _LineCandidate {
  final String rawText;
  final String text;
  final int order;
  final double normalizedCx;
  final double normalizedCy;
  final double normalizedWidth;
  final double normalizedHeight;
  final double prominence;
  final int rowGroup;
  final List<int> sourceOrders;
  final String? labelHint;

  _LineCandidate({
    required this.rawText,
    required this.text,
    required this.order,
    this.normalizedCx = 0.5,
    required this.normalizedCy,
    this.normalizedWidth = 0.8,
    this.normalizedHeight = 0.1,
    this.prominence = 0.5,
    this.rowGroup = -1,
    List<int>? sourceOrders,
    this.labelHint,
  }) : sourceOrders = sourceOrders ?? [order];

  _LineCandidate copyWith({
    String? rawText,
    String? text,
    int? order,
    double? normalizedCx,
    double? normalizedCy,
    double? normalizedWidth,
    double? normalizedHeight,
    double? prominence,
    int? rowGroup,
    List<int>? sourceOrders,
    String? labelHint,
  }) {
    return _LineCandidate(
      rawText: rawText ?? this.rawText,
      text: text ?? this.text,
      order: order ?? this.order,
      normalizedCx: normalizedCx ?? this.normalizedCx,
      normalizedCy: normalizedCy ?? this.normalizedCy,
      normalizedWidth: normalizedWidth ?? this.normalizedWidth,
      normalizedHeight: normalizedHeight ?? this.normalizedHeight,
      prominence: prominence ?? this.prominence,
      rowGroup: rowGroup ?? this.rowGroup,
      sourceOrders: sourceOrders ?? this.sourceOrders,
      labelHint: labelHint ?? this.labelHint,
    );
  }
}

class _OcrDocument {
  final List<_LineCandidate> lines;

  const _OcrDocument._(this.lines);

  factory _OcrDocument.fromCandidates(List<_LineCandidate> candidates) {
    final sorted = List<_LineCandidate>.from(candidates)
      ..sort((a, b) {
        final dy = a.normalizedCy.compareTo(b.normalizedCy);
        if (dy.abs() > 0.012) return dy;
        return a.normalizedCx.compareTo(b.normalizedCx);
      });

    final withRows = <_LineCandidate>[];
    final rowCenters = <double>[];
    for (final candidate in sorted) {
      final threshold = max(0.018, candidate.normalizedHeight * 0.75);
      var row = -1;
      for (var i = 0; i < rowCenters.length; i++) {
        if ((candidate.normalizedCy - rowCenters[i]).abs() <= threshold) {
          row = i;
          rowCenters[i] = (rowCenters[i] + candidate.normalizedCy) / 2;
          break;
        }
      }
      if (row == -1) {
        row = rowCenters.length;
        rowCenters.add(candidate.normalizedCy);
      }
      withRows.add(candidate.copyWith(rowGroup: row));
    }
    withRows.sort((a, b) => a.order.compareTo(b.order));
    return _OcrDocument._(withRows);
  }

  List<_LineCandidate> contextualCandidates({required String logPrefix}) {
    if (lines.length < 2) return lines;

    final grouped = <int, List<_LineCandidate>>{};
    for (final line in lines) {
      grouped.putIfAbsent(line.rowGroup, () => []).add(line);
    }

    final result = <_LineCandidate>[];
    for (final row in grouped.values) {
      row.sort((a, b) => a.normalizedCx.compareTo(b.normalizedCx));
      if (row.length == 1 || !_shouldMergeRow(row)) {
        result.addAll(row);
        continue;
      }

      final mergedRaw = row.map((line) => line.rawText).join(' | ');
      final mergedText = row.map((line) => line.text).join(' | ');
      final left = row
          .map((line) => line.normalizedCx - line.normalizedWidth / 2)
          .reduce(min);
      final right = row
          .map((line) => line.normalizedCx + line.normalizedWidth / 2)
          .reduce(max);
      final sourceOrders = row.expand((line) => line.sourceOrders).toList();
      result.add(_LineCandidate(
        rawText: mergedRaw,
        text: mergedText,
        order: row.map((line) => line.order).reduce(min),
        normalizedCx: (left + right) / 2,
        normalizedCy:
            row.map((line) => line.normalizedCy).reduce((a, b) => a + b) /
                row.length,
        normalizedWidth: right - left,
        normalizedHeight: row.map((line) => line.normalizedHeight).reduce(max),
        prominence: row.map((line) => line.prominence).reduce(max),
        rowGroup: row.first.rowGroup,
        sourceOrders: sourceOrders,
        labelHint: _mergedLabelHint(row),
      ));
      ScanLogger.instance.info(
        logPrefix,
        'Merged OCR row: "${row.map((line) => line.text).join(' | ')}"',
      );
    }

    result.sort((a, b) => a.order.compareTo(b.order));
    return result;
  }

  static bool _shouldMergeRow(List<_LineCandidate> row) {
    if (row.length < 2 || row.length > 4) return false;
    if (row.any((line) =>
        SmartCardParser._standaloneContextLabel(
          line.rawText,
        ) !=
        null)) {
      return false;
    }

    final rowText = row.map((line) => line.text).join(' ');
    if (SmartCardParser._emailRx.hasMatch(rowText) ||
        SmartCardParser._websiteRx.hasMatch(rowText)) {
      return false;
    }

    final hasPersonPair = row
            .where((line) => SmartCardParser._looksLikePersonName(line.text))
            .length >=
        2;
    final hasPhonePair = SmartCardParser._phoneRx
            .allMatches(rowText)
            .where(
                (match) => SmartCardParser._isLikelyPhone(match.group(0) ?? ''))
            .length >=
        2;
    return hasPersonPair || hasPhonePair;
  }

  static String? _mergedLabelHint(List<_LineCandidate> row) {
    final hints = row.map((line) => line.labelHint).whereType<String>();
    if (hints.isEmpty) return null;
    final counts = <String, int>{};
    for (final hint in hints) {
      counts[hint] = (counts[hint] ?? 0) + 1;
    }
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }
}

enum _ContextHint {
  name,
  company,
  designation,
  email,
  mobile,
  office,
  website,
  address,
  secondaryAddress,
  nameLabel,
  companyLabel,
  designationLabel,
  emailLabel,
  mobileLabel,
  officeLabel,
  websiteLabel,
  addressLabel,
  secondaryAddressLabel;

  bool get isStandaloneLabel {
    switch (this) {
      case _ContextHint.nameLabel:
      case _ContextHint.companyLabel:
      case _ContextHint.designationLabel:
      case _ContextHint.emailLabel:
      case _ContextHint.mobileLabel:
      case _ContextHint.officeLabel:
      case _ContextHint.websiteLabel:
      case _ContextHint.addressLabel:
      case _ContextHint.secondaryAddressLabel:
        return true;
      default:
        return false;
    }
  }

  _ContextHint get asStandaloneLabel {
    switch (this) {
      case _ContextHint.name:
        return _ContextHint.nameLabel;
      case _ContextHint.company:
        return _ContextHint.companyLabel;
      case _ContextHint.designation:
        return _ContextHint.designationLabel;
      case _ContextHint.email:
        return _ContextHint.emailLabel;
      case _ContextHint.mobile:
        return _ContextHint.mobileLabel;
      case _ContextHint.office:
        return _ContextHint.officeLabel;
      case _ContextHint.website:
        return _ContextHint.websiteLabel;
      case _ContextHint.address:
        return _ContextHint.addressLabel;
      case _ContextHint.secondaryAddress:
        return _ContextHint.secondaryAddressLabel;
      default:
        return this;
    }
  }
}
