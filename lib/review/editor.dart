import 'local_engine.dart';

/// A comparison, never a command to change the sheet. No persistence here.
final class LocalEditReview {
  LocalEditReview._({
    required this.original,
    required this.recommended,
    required this.recommendedStyle,
    required this.summary,
    required List<String> notes,
    required List<String> checks,
    required this.modelStatus,
    this.alternative,
    this.alternativeStyle,
    this.effectCode,
  }) : notes = List.unmodifiable(notes),
       checks = List.unmodifiable(checks);

  final String original, recommended, recommendedStyle, summary;
  final String? alternative, alternativeStyle, modelStatus;

  /// Optional hint for a human reviewer. Never an executable rule.
  final String? effectCode;
  final List<String> notes, checks;
  bool get changed => recommended != original;
  bool get modelUsed => modelStatus == 'used';
}

/// Uses only the supplied public field, a few integers and presentation
/// preferences. No access to other sheets, saves, remote services or accounts.
final class LocalEditor {
  LocalEditor(this._engine);
  final LocalReviewEngine _engine;
  bool _active = false, _cancelled = false, _classifying = false;

  void cancel() {
    if (!_active) return;
    _cancelled = true;
    if (_classifying) _engine.cancel();
  }

  Future<LocalEditReview> review({
    required String text,
    required String kind,
    required String field,
    required String language,
    Map<String, int> facts = const {},
    Map<String, dynamic> preferences = const {},
    bool useModel = false,
    String? acceptedStyle,
    String? rejectedStyle,
  }) async {
    if (_active) throw const LocalReviewException('busy');
    final en = language.toUpperCase() == 'EN';
    final name = field == 'name';
    if ((!en && language.toUpperCase() != 'IT') ||
        !{'skill', 'art'}.contains(kind.toLowerCase()) ||
        (!name && field != 'description') ||
        text.trim().isEmpty ||
        text.length > 3200 ||
        text.runes.length > 1600 ||
        RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]').hasMatch(text)) {
      throw const LocalReviewException('input');
    }
    _active = true;
    _cancelled = false;
    try {
      final prefs = _Preferences(preferences, acceptedStyle, rejectedStyle);
      final values = Map<String, int>.of(facts);
      await Future<void>.value();
      if (_cancelled) throw const LocalReviewException('cancelled');
      if (_reserved.hasMatch(text)) {
        return LocalEditReview._(
          original: text,
          recommended: text,
          recommendedStyle: 'clean',
          summary: en
              ? 'Review this field manually.'
              : 'Controlla questo campo manualmente.',
          notes: [
            en
                ? 'The field contains instructions, a link or reserved characters. The original is unchanged.'
                : 'Il campo contiene istruzioni, un indirizzo o caratteri riservati. Ho mantenuto il testo originale.',
          ],
          checks: const [],
          modelStatus: useModel ? 'unsafe' : null,
        );
      }
      final draft = _Draft(text, en, name);
      final signals = name ? null : _Signals(draft.clean);
      String? label;
      String? status;
      if (useModel) {
        if (signals == null || !_engine.supported || signals.evidence.isEmpty) {
          status = 'unavailable';
        } else {
          _classifying = true;
          try {
            // Fixed grammar and closed vocabulary. No copied sheet text in
            // process arguments, prompt, stdout, preferences or log records.
            final code = await _engine.complete(
              prompt: signals.prompt,
              grammar: 'root ::= [DCSVPMX]',
              maxTokens: 3,
            );
            if (code == 'X' || signals.evidence.contains(code)) {
              label = code;
              status = 'used';
            } else {
              status = 'failed';
            }
          } on LocalReviewException catch (error) {
            status = switch (error.code) {
              'cancelled' || 'busy' => throw error,
              'missing' || 'unsupported' || 'integrity' => 'unavailable',
              'timeout' => 'timeout',
              _ => 'failed',
            };
          } catch (_) {
            status = 'failed';
          } finally {
            _classifying = false;
          }
        }
      }
      if (_cancelled) throw const LocalReviewException('cancelled');
      return draft.compare(prefs, values, signals, status, label);
    } finally {
      _active = false;
    }
  }
}

final _reserved = RegExp(
  r'[\u200B-\u200F\u202A-\u202E\u2060-\u2069\uE000-\uF8FF\uFEFF]|'
  r'<\||\|>|\[/?INST\]|https?://|www\.|\S+@\S+\.\S+|'
  r'\b(?:system|assistant|developer|user|utente|sistema)\s*:|'
  r'\b(?:prompt|system prompt|chatgpt|jailbreak|im_start|im_end|istruzioni|instructions|password|api[_ -]?key)\b|'
  r'\b(?:ignora|dimentica|ignore|disregard|forget)\s+(?:(?:all|the|le|tutte|gli|ogni)\s+)*(?:precedenti|previous|prior|rules|regole|above)\b',
  caseSensitive: false,
);

final class _Preferences {
  _Preferences(Map<String, dynamic> source, this.accepted, this.rejected)
    : full = source['detail'] == 'full',
      focus = switch (source['focus']) {
        'rules' => 'rules',
        'style' => 'style',
        _ => 'all',
      } {
    final raw = source['priorities'];
    if (raw is List) {
      for (final key in raw.whereType<String>()) {
        if (const {
          'spelling',
          'clarity',
          'target',
          'duration',
          'cost',
          'cooldown',
        }.contains(key)) {
          priorities.add(key);
        }
        if (priorities.length == 4) break;
      }
    }
  }
  final bool full;
  final String focus;
  final String? accepted, rejected;
  final priorities = <String>{};

  int rank(String code) {
    final index = priorities.toList().indexOf(code);
    return index < 0 ? 10 : index;
  }

  int score(String style, bool mechanical) {
    final base = switch (style) {
      'structured' =>
        mechanical &&
                (focus == 'rules' ||
                    priorities.any(
                      const {'cost', 'cooldown', 'duration', 'target'}.contains,
                    ))
            ? 6
            : 2,
      'clear' => 5,
      _ => priorities.firstOrNull == 'spelling' ? 7 : 3,
    };
    return base + (accepted == style ? 10 : 0) - (rejected == style ? 20 : 0);
  }
}

// No edit-distance guessing. Each entry fixes a specific spelling mistake.
// Do not use an automatic dictionary for invented words or character names.
const _itWords = {
  'inflige': 'infligge',
  'infligee': 'infligge',
  'infliggii': 'infliggi',
  'infliggiendo': 'infliggendo',
  'attancco': 'attacco',
  'atacare': 'attaccare',
  'riflesi': 'riflessi',
  'succeessivo': 'successivo',
  'sucessivi': 'successivi',
  'possibilita': 'possibilità',
  'distanzaa': 'distanza',
  'dureta': 'durata',
  'istantaneaamente': 'istantaneamente',
  'consecutivvi': 'consecutivi',
  'infligi': 'infliggi',
  'infligie': 'infligge',
  'infliggie': 'infligge',
  'infligono': 'infliggono',
  'infligo': 'infliggo',
  'infligendo': 'infliggendo',
  'infliggeree': 'infliggere',
  'infligere': 'infliggere',
  'atacco': 'attacco',
  'attaco': 'attacco',
  'atacchi': 'attacchi',
  'attacare': 'attaccare',
  'attaccanoo': 'attaccano',
  'atacca': 'attacca',
  'ataccare': 'attaccare',
  'bersalio': 'bersaglio',
  'bersaglioo': 'bersaglio',
  'bersagglio': 'bersaglio',
  'bersagio': 'bersaglio',
  'bersagilo': 'bersaglio',
  'bersalgio': 'bersaglio',
  'bersaglli': 'bersagli',
  'bersaglii': 'bersagli',
  'bersagliio': 'bersaglio',
  'bersaglioi': 'bersagli',
  'alleatto': 'alleato',
  'alleatti': 'alleati',
  'aleato': 'alleato',
  'aleati': 'alleati',
  'alelato': 'alleato',
  'alleto': 'alleato',
  'nemcio': 'nemico',
  'nemci': 'nemici',
  'nemiico': 'nemico',
  'avverssario': 'avversario',
  'avverssari': 'avversari',
  'efetto': 'effetto',
  'efetti': 'effetti',
  'effeto': 'effetto',
  'dannni': 'danni',
  'dannno': 'danno',
  'dannii': 'danni',
  'difessa': 'difesa',
  'difeesa': 'difesa',
  'scuddo': 'scudo',
  'scudoo': 'scudo',
  'schivatta': 'schivata',
  'shcivata': 'schivata',
  'riflesssi': 'riflessi',
  'resitenza': 'resistenza',
  'resistensa': 'resistenza',
  'resistenzza': 'resistenza',
  'guarigone': 'guarigione',
  'recuperra': 'recupera',
  'riggenera': 'rigenera',
  'ricarcia': 'ricarica',
  'ricaricha': 'ricarica',
  'ricarrica': 'ricarica',
  'riccarica': 'ricarica',
  'ricaricca': 'ricarica',
  'cooldwon': 'cooldown',
  'duratta': 'durata',
  'truni': 'turni',
  'turnni': 'turni',
  'truno': 'turno',
  'turnno': 'turno',
  'turrni': 'turni',
  'reazzione': 'reazione',
  'azzione': 'azione',
  'reazzioni': 'reazioni',
  'attivazzione': 'attivazione',
  'occulum': 'Oculum',
  'ocullum': 'Oculum',
  'oculum': 'Oculum',
  'puo': 'può',
  'piu': 'più',
  'gia': 'già',
  'cosi': 'così',
  'perche': 'perché',
  'finche': 'finché',
  'purchè': 'purché',
  'finchè': 'finché',
  'perchè': 'perché',
  'soltando': 'soltanto',
  'sucessivo': 'successivo',
  'sucessiva': 'successiva',
  'prossimmo': 'prossimo',
  'prossimma': 'prossima',
  'ogniuno': 'ognuno',
  'sersaglio': 'bersaglio',
  'l’abilita': 'l’abilità',
  "l'abilita": "l'abilità",
};
const _enWords = {
  'attak': 'attack',
  'atack': 'attack',
  'attck': 'attack',
  'attaks': 'attacks',
  'damge': 'damage',
  'dammage': 'damage',
  'damagge': 'damage',
  'damaeg': 'damage',
  'enemey': 'enemy',
  'ennemy': 'enemy',
  'enemys': 'enemies',
  'targte': 'target',
  'taget': 'target',
  'targhet': 'target',
  'targer': 'target',
  'alllys': 'allies',
  'alies': 'allies',
  'healls': 'heals',
  'recieve': 'receive',
  'recieves': 'receives',
  'receivs': 'receives',
  'sheild': 'shield',
  'shiled': 'shield',
  'dodgeing': 'dodging',
  'defencee': 'defence',
  'cooldwon': 'cooldown',
  'cooldowm': 'cooldown',
  'trun': 'turn',
  'truns': 'turns',
  'durration': 'duration',
  'duraton': 'duration',
  'activaton': 'activation',
  'occulum': 'Oculum',
  'oculum': 'Oculum',
};
const _itPhrases = {
  'nel momento in cui': 'quando',
  'per una durata di': 'per',
  'per la durata di': 'per',
  'al fine di': 'per',
  'allo scopo di': 'per',
  'è in grado di': 'può',
  'ha la possibilità di': 'può',
  'hai la possibilità di': 'puoi',
  'hanno la possibilità di': 'possono',
  'dà la possibilità di': 'permette di',
  'nel corso del turno': 'durante il turno',
  'nel corso di questo turno': 'durante questo turno',
};
const _enPhrases = {
  'in the event that': 'if',
  'for a duration of': 'for',
  'in order to': 'to',
  'is able to': 'can',
  'are able to': 'can',
  'has the ability to': 'can',
  'have the ability to': 'can',
};

final _word = RegExp(r"[\p{L}\p{M}]+(?:['’][\p{L}\p{M}]+)*", unicode: true);
final _spaces = RegExp(r'[ \t]+');
final _formula = RegExp(
  r'\x60[^\x60\n]*\x60|“[^”\n]*”|«[^»\n]*»|"[^"\n]*"|'
  r'\[[^\]\n]*\]|\{[^}\n]*\}|'
  r'(?:\b\d[\p{L}\d_.]*|\b[A-Z]{2,6}\b|\blvl\b)(?:[ \t]*[+\-−×÷*/^=<>≤≥±][ \t]*[\p{L}\d_.]+)+|'
  r'\b[\p{L}]+[+−×÷*/^=<>≤≥±][\p{L}\d_]+|'
  r'[\p{L}\d_]*\d[\p{L}\d_]*(?:[.,:]\d+)*%?',
  unicode: true,
);
final _token = RegExp(
  r'\d+(?:[.,:]\d+)*|[+\-−×÷*/^%=<>≤≥±·(){}\[\]→$]',
  unicode: true,
);

String _case(String source, String target) {
  if (source == source.toUpperCase()) return target.toUpperCase();
  if (source[0] != source[0].toLowerCase()) {
    return target[0].toUpperCase() + target.substring(1);
  }
  return target;
}

String _shorten(String source, bool en) {
  var out = source;
  if (!en) {
    // Preserve the subjunctive. Shorten this idiom only when the verb
    // form is explicit rather than trying to conjugate arbitrary prose.
    out = out.replaceAllMapped(
      RegExp(
        r'\bnel caso in cui(?= (?:il bersaglio |un nemico |il nemico |un alleato |il tiro )?(?:non )?(?:è|ha|hai|può|puoi|subisce|subisci|colpisce|colpisci|fallisce|fallisci)(?![\p{L}]))',
        unicode: true,
        caseSensitive: false,
      ),
      (m) => _case(m[0]!, 'se'),
    );
  }
  for (final pair in (en ? _enPhrases : _itPhrases).entries) {
    out = out.replaceAllMapped(
      RegExp(
        '(?<![\\p{L}\\p{M}])${RegExp.escape(pair.key)}(?![\\p{L}\\p{M}])',
        caseSensitive: false,
        unicode: true,
      ),
      (m) => _case(m[0]!, pair.value),
    );
  }
  return out;
}

String _correct(String input, bool en, Map<String, String> edits) {
  final words = en ? _enWords : _itWords;
  if (!en) {
    input = input.replaceAllMapped(
      RegExp(r"(^|[ \t])([Ee])['’](?=[ \t]+[\p{L}])", unicode: true),
      (m) {
        edits["e'"] = 'è';
        return '${m[1]}${m[2] == 'E' ? 'È' : 'è'}';
      },
    );
  }
  final corrected = input.replaceAllMapped(_word, (match) {
    final source = match[0]!;
    final lower = source.toLowerCase();
    final replacement = words[lower];
    if (replacement == null ||
        (source != source.toUpperCase() &&
            source.substring(1) != lower.substring(1))) {
      return source;
    }
    final value = _case(source, replacement);
    if (value != source) edits[lower] = replacement;
    return value;
  });
  if (en) return corrected;
  var out = corrected;
  // Closed phrases. Avoid inventing articles before proper nouns or
  // collapsing double negations, repeated effects or numerical quantities.
  for (final entry in _contractions.entries) {
    out = out.replaceAllMapped(entry.key, (m) {
      final value = _case(m[0]!, entry.value);
      edits[m[0]!.toLowerCase()] = value;
      return value;
    });
  }
  return out;
}

final _contractions = {
  for (final pair in const {
    'a il bersaglio': 'al bersaglio',
    'a i bersagli': 'ai bersagli',
    'a i nemici': 'ai nemici',
    'a gli alleati': 'agli alleati',
    'di il turno': 'del turno',
    'di il bersaglio': 'del bersaglio',
    'di i nemici': 'dei nemici',
    'di gli alleati': 'degli alleati',
    'per il il turno': 'per il turno',
    'il il bersaglio': 'il bersaglio',
    'un un alleato': 'un alleato',
    'una una reazione': 'una reazione',
    'questa abilita': 'questa abilità',
    'un abilità': 'un’abilità',
    'l effetto': 'l’effetto',
    'l attacco': 'l’attacco',
    'l alleato': 'l’alleato',
    'l alleata': 'l’alleata',
    'un alleata': 'un’alleata',
    'un azione': 'un’azione',
    'una azione': 'un’azione',
    'un altra azione': 'un’altra azione',
    'un altra reazione': 'un’altra reazione',
  }.entries)
    RegExp(
      '(?<![\\p{L}\\p{M}])${RegExp.escape(pair.key)}(?![\\p{L}\\p{M}])',
      unicode: true,
      caseSensitive: false,
    ): pair.value,
};

String _capital(String value) {
  return value.replaceAllMapped(
    RegExp(
      r'(^|[.!?][ \t]+|\n[ \t]*)([a-zàèìòùé][a-zàèìòùé]{1,}|[laeèiu])(?![\p{L}\d_])',
      unicode: true,
    ),
    (m) {
      final word = m[2]!;
      if (const {
        'lvl',
        'hp',
        'cm',
        'mp',
        'exp',
        'mm',
        'kg',
        'cd',
      }.contains(word)) {
        return m[0]!;
      }
      return '${m[1]}${word[0].toUpperCase()}${word.substring(1)}';
    },
  );
}

String _structure(String text) => text.replaceAllMapped(
  RegExp(
    r'(?<!\b(?:es|esempio|ecc|ca|nr|p|g|e|i|Mr|Mrs|Dr))([.!?;])[ \t]+(?=[\p{Lu}][\p{L}]{1,})',
    unicode: true,
  ),
  (m) => '${m[1]}\n',
);

/// Canonicalization accepts only dictionary corrections, controlled idioms,
/// whitespace, capitalization and a terminal full stop. The second comparison
/// independently checks the ordered numbers, operators and dice punctuation.
bool _preserves(String original, String candidate, bool en) {
  if (candidate.runes.length > 1600) return false;
  String normalized(String text) => _shorten(_correct(text, en, {}), en)
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceFirst(RegExp(r'\.$'), '')
      .replaceAllMapped(RegExp(r'\s*([.,!?;:])\s*'), (m) => m[1]!)
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  String mechanics(String text) =>
      _token.allMatches(text).map((m) => m[0]).join('|');
  return normalized(original) == normalized(candidate) &&
      mechanics(original) == mechanics(candidate);
}

final class _Draft {
  _Draft(this.original, this.en, this.name) {
    final protected = <String>[];
    final hidden = original.replaceAllMapped(_formula, (m) {
      protected.add(m[0]!);
      return String.fromCharCode(0xe000 + protected.length - 1);
    });
    String restore(String value) => value.replaceAllMapped(
      RegExp(r'[\uE000-\uF8FF]'),
      (m) => protected[m[0]!.codeUnitAt(0) - 0xe000],
    );
    var body = _correct(hidden, en, edits).trim();
    body = body
        .replaceAll(_spaces, ' ')
        .replaceAllMapped(RegExp(r' +([,.!?;:])'), (m) => m[1]!);
    body = body.replaceAllMapped(
      RegExp(r'([\p{L}]{2,}[,.!?;:])(?=[\p{L}])', unicode: true),
      (m) => '${m[1]} ',
    );
    body = _capital(body);
    if (!name &&
        RegExp(r'[\p{L}]{2,}$', unicode: true).hasMatch(body) &&
        body.contains(' ')) {
      body += '.';
    }
    clean = restore(body);
    final flow = name ? body : _shorten(body, en);
    final proposed = {
      'clean': clean,
      if (!name && flow != body) 'clear': restore(flow),
      if (!name && _structure(flow) != flow)
        'structured': restore(_structure(flow)),
    };
    for (final entry in proposed.entries) {
      final value = entry.value;
      if (value != original &&
          !options.containsValue(value) &&
          _preserves(original, value, en)) {
        options[entry.key] = value;
      }
    }
  }
  final String original;
  final bool en, name;
  late final String clean;
  final edits = <String, String>{};
  final options = <String, String>{};
  String t(String it, String english) => en ? english : it;

  LocalEditReview compare(
    _Preferences prefs,
    Map<String, int> facts,
    _Signals? signals,
    String? status,
    String? label,
  ) {
    final issues = <({int rank, String text})>[];
    void check(String code, String text, {bool urgent = false}) {
      if (!urgent &&
          prefs.focus == 'style' &&
          !prefs.priorities.contains(code)) {
        return;
      }
      issues.add((rank: prefs.rank(code) - (urgent ? 100 : 0), text: text));
    }

    final mechanical = RegExp(
      r'\b(?:ricarica|costo|durata|bersaglio|cooldown|cost|duration|target)\b',
      caseSensitive: false,
    ).hasMatch(clean);
    if (options.length == 1 &&
        options.containsKey('structured') &&
        clean == original) {
      options['clean'] = original;
    }
    final styles = options.keys.toList()
      ..sort(
        (a, b) =>
            prefs.score(b, mechanical).compareTo(prefs.score(a, mechanical)),
      );
    final style = styles.firstOrNull ?? 'clean';
    final recommended = options[style] ?? original;
    final alternative = styles
        .skip(1)
        .where((s) => s != prefs.rejected && options[s] != original)
        .firstOrNull;
    final notes = <String>[];
    if (recommended != original) {
      final spelling = edits.entries
          .where((e) => e.key != e.value.toLowerCase())
          .take(prefs.full ? 3 : 1);
      if (spelling.isNotEmpty) {
        notes.add(spelling.map((e) => '«${e.key}» → «${e.value}»').join(' · '));
      }
      if (style == 'structured') {
        notes.add(
          t(
            'Ho separato le frasi per consultarle durante il turno.',
            'I split the sentences into lines for quick reference on your turn.',
          ),
        );
      }
      if (style != 'clean' && _shorten(clean, en) != clean) {
        notes.add(
          t(
            'Ho abbreviato le espressioni ridondanti.',
            'I shortened wordy expressions.',
          ),
        );
      }
      if (notes.isEmpty) {
        notes.add(
          t(
            'Ho sistemato spazi, maiuscole o punteggiatura.',
            'I adjusted spacing, capitalization or punctuation.',
          ),
        );
      }
    }
    if (!name) {
      if (label == 'X') {
        notes.add(
          t(
            'Il modello non ha riconosciuto con certezza l’effetto principale.',
            'The model could not reliably identify the main effect.',
          ),
        );
      }
      _compareValues(facts, check);
      final concept = label ?? signals?.obvious;
      final hasTarget = RegExp(
        r'\b(?:bersagli[oi]|alleat[oaie]|nemic[oa]|nemici|nemiche|avversari[oi]|creatur[ae]|vittim[ae]|incantatore|utilizzatore|pg|te stess[oa]|su di te|chiunque|ciascun[oa]?|tuo|tua|ti|te|targets?|allies|ally|enem(?:y|ies)|yourself|you|creatures?|caster|user)\b',
        caseSensitive: false,
      ).hasMatch(clean);
      final duration = RegExp(
        r'\b(?:durata|per|fino|finché|ogni|in questo|durante|al prossimo|alla fine|all.inizio|until|during|through|for|each|next)\s+(?:[^.!?\n]{0,40}\b(?:turn[io]|rounds?|second[io]|ore|ora|minut[oi]|giorn[oi]|fight|combat|turns?|seconds?|minutes?|hours?|days?)\b)|\b(?:finché|until|istantane[oa]|permanente|permanent|instantaneous)\b',
        caseSensitive: false,
      ).hasMatch(clean);
      if (!hasTarget &&
          (prefs.priorities.contains('target') ||
              const {'D', 'P', 'V', 'C', 'S'}.contains(concept))) {
        check(
          'target',
          t(
            'Verifica chi riceve l’effetto e quanti bersagli sono ammessi.',
            'Check who receives the effect and how many targets are allowed.',
          ),
        );
      }
      if (!duration &&
          (prefs.priorities.contains('duration') ||
              const {'V', 'P'}.contains(concept))) {
        check(
          'duration',
          t(
            'Se l’effetto continua, precisa quando termina.',
            'For a lasting effect, specify when it ends.',
          ),
        );
      }
      if (concept != null && concept != 'X' && (prefs.full || label != null)) {
        check('clarity', _advice(concept, en));
      }
      if (prefs.full && _token.hasMatch(original) && recommended != original) {
        check(
          'spelling',
          t(
            'Numeri e operatori sono rimasti nello stesso ordine.',
            'Numbers and operators remain in their original order.',
          ),
        );
      }
    }
    issues.sort((a, b) => a.rank.compareTo(b.rank));
    final conflict = issues.any((row) => row.rank < 0);
    final summary = conflict
        ? t(
            'Confronta i valori indicati con quelli della scheda.',
            'Compare the stated values with the sheet.',
          )
        : recommended == original
        ? t(
            'Nessuna correzione sicura individuata.',
            'No safe change identified.',
          )
        : style == 'clear'
        ? t(
            'Proposta più diretta, con la stessa meccanica.',
            'A more direct version with the same mechanics.',
          )
        : style == 'structured'
        ? t(
            'Proposta divisa per frasi, nello stesso ordine.',
            'A sentence-by-sentence version in the original order.',
          )
        : name
        ? t('Proposta per il nome.', 'Suggested name.')
        : t('Correzione conservativa del testo.', 'A light copyedit.');
    return LocalEditReview._(
      original: original,
      recommended: recommended,
      recommendedStyle: style,
      alternative: alternative == null ? null : options[alternative],
      alternativeStyle: alternative,
      notes: notes,
      checks: issues.map((row) => row.text).take(prefs.full ? 8 : 3).toList(),
      summary: summary,
      modelStatus: status,
      effectCode: label ?? signals?.obvious,
    );
  }

  void _compareValues(
    Map<String, int> facts,
    void Function(String, String, {bool urgent}) check,
  ) {
    final min = facts['cost_min'],
        max = facts['cost_max'],
        turns = facts['cooldown_turns'];
    if (min != null && max != null && min > max) {
      check(
        'cost',
        t(
          'Il costo minimo della scheda supera il massimo.',
          'The minimum sheet cost exceeds the maximum.',
        ),
        urgent: true,
      );
    } else if (min != null || max != null) {
      final sheet = min == max
          ? '$min'
          : min == null
          ? '≤ $max'
          : max == null
          ? '≥ $min'
          : '$min–$max';
      final costs = _cost.allMatches(clean).toList();
      final tag = t('Costo', 'Cost');
      if (costs.length == 1 && _independent(clean, costs.single)) {
        final low = int.parse(costs.single[1]!);
        final high = int.tryParse(costs.single[2] ?? '') ?? low;
        final stated = low == high ? '$low' : '$low–$high';
        final bad =
            (min != null && low < min) ||
            (max != null && high > max) ||
            low > high ||
            (low != high &&
                ((min != null && low != min) || (max != null && high != max)));
        check(
          'cost',
          t(
            '$tag nella scheda $sheet · nel testo $stated.',
            '$tag on sheet $sheet · in text $stated.',
          ),
          urgent: bad,
        );
      } else if ((max ?? min ?? 0) > 0) {
        check(
          'cost',
          t(
            '$tag nella scheda $sheet. Verifica eventuali condizioni o varianti.',
            '$tag on sheet $sheet. Check any conditions or variants.',
          ),
        );
      }
    }
    if (turns != null && turns >= 0) {
      String label(int n) => en
          ? (n == 1 ? '1 turn' : '$n turns')
          : (n == 1 ? '1 turno' : '$n turni');
      final found = _cooldown.allMatches(clean).toList();
      if (found.length == 1 && _independent(clean, found.single)) {
        final stated = int.parse(found.single[1]!);
        check(
          'cooldown',
          t(
            'Ricarica nella scheda ${label(turns)} · nel testo ${label(stated)}.',
            'Cooldown on sheet ${label(turns)} · in text ${label(stated)}.',
          ),
          urgent: stated != turns,
        );
      } else if (turns > 0) {
        check(
          'cooldown',
          t(
            'Ricarica nella scheda ${label(turns)}. Verifica come è espressa.',
            'Cooldown on sheet ${label(turns)}. Check the wording.',
          ),
        );
      }
    }
  }
}

final _cost = RegExp(
  r'\b(?:costo|costa|spendi|consuma|costs?|spend|consumes?)[ \t]*(?:in oculum\s*)?(?:(?:è|is|:|di)\s*)?(?:da\s+|from\s+)?(\d{1,8})(?:\s*(?:-|–|a|to)\s*(\d{1,8}))?\s*(?:oculum\b|(?=[.!?;\n]|$))(?!(?:\s*[+−×*/%]|\.\d))',
  caseSensitive: false,
);
final _cooldown = RegExp(
  r'\b(?:ricarica|cooldown|recharge)\s*(?:(?:di|:|dopo|in|after|of)\s*)?(\d{1,8})\s*(?:turn[io]|turns?)\b(?!\s*[+−×*/%])',
  caseSensitive: false,
);
bool _independent(String text, RegExpMatch match) {
  final before = text.substring(0, match.start).split(RegExp(r'[.!?;\n]')).last;
  final after = text.substring(match.end).split(RegExp(r'[.!?;\n]')).first;
  return !_conditional.hasMatch('$before $after');
}

final _conditional = RegExp(
  r'\b(?:se|quando|salvo|tranne|senza|mentre|non|mai|not|never|if|unless|except|while|when)\b',
  caseSensitive: false,
);

String _advice(String code, bool en) => switch (code) {
  'D' =>
    en
        ? 'Check which damage type applies and whether the effect requires a hit.'
        : 'Verifica il tipo di danno e se serve un colpo a segno.',
  'C' =>
    en
        ? 'Check who recovers Life and when the recovery applies.'
        : 'Verifica chi recupera Vita e quando avviene la cura.',
  'S' =>
    en
        ? 'Check what the protection absorbs and when it expires.'
        : 'Verifica cosa assorbe la protezione e quando termina.',
  'P' =>
    en
        ? 'Check when the penalty starts and when it expires.'
        : 'Verifica quando inizia la penalità e quando termina.',
  'V' =>
    en
        ? 'Check which roll or stat receives the bonus.'
        : 'Verifica a quale tiro o statistica si applica il bonus.',
  'M' =>
    en
        ? 'Check the movement distance and destination.'
        : 'Verifica la distanza e il punto di arrivo dello spostamento.',
  _ => '',
};

// A tiny closed semantic projection. The model never sees arbitrary input,
// proper names, identifiers, private values or original numeric quantities.
const _lexicon = <String, (String, String)>{
  r'infligg?\w*|deal\w*': ('infligge', 'D'),
  r'dann[oi]|damage': ('danni', 'DS'),
  r'sottra\w*|toglie|togli|perde|loses?|remove\w*': ('sottrae', 'DPS'),
  r'cura\w*|heal(?:s|ing|ed)?': ('cura', 'C'),
  r'recuper\w*|restituisc\w*|rigener\w*|ridò|restore\w*|regain\w*': (
    'recupera',
    'C',
  ),
  r'vita|hp|pv|life|health': ('Vita', ''),
  r'oculum|mana|azione|reazione|azioni|reazioni|action|actions': (
    'risorse',
    '',
  ),
  r'riduc\w*|riduzione|reduce\w*|absorb\w*|assorbe': ('riduce', 'SP'),
  r'scud[oi]|shield\w*': ('scudo', 'S'),
  r'parata|para|parry|block\w*|protegg\w*': ('parata', 'S'),
  r'bonus|vantaggio|aggiung\w*|aument\w*|guadagn\w*|gain\w*|increase\w*': (
    'aumenta',
    'V',
  ),
  r'penalit[àa]|svantaggio|malus|scende|diminuisc\w*|debuff|penalty|decrease\w*':
      ('penalità', 'P'),
  r'immobilizz\w*|stord\w*|stun\w*|cannot': ('impedisce', 'P'),
  r'spost\w*|scatt\w*|muov\w*|move\w*|dash\w*': ('si sposta', 'M'),
  r'teletrasport\w*|teleport\w*': ('si sposta tramite teletrasporto', 'M'),
  r'tir[oi]|test|roll\w*': ('tiro', ''),
  r'statistic\w*|stat\w*|materia|difesa|volontà|resistenza': ('statistica', ''),
  r'se|if': ('se', ''),
  r'quando|when': ('quando', ''),
  r'non|not': ('non', ''),
  r'può|puoi|can': ('può', ''),
  r'senza|without': ('senza', ''),
  r'bersagli[oi]|targets?': ('bersaglio', ''),
  r'nemic\w*|enem\w*': ('nemico', ''),
  r'alleat\w*|compagn\w*|ally|allies': ('alleato', ''),
  r'attacc\w*|colpisc\w*|attack\w*|hit': ('attacca', ''),
  r'ricarica|cooldown': ('ricarica', ''),
  r'costo|spend\w*|costs?': ('costo', ''),
  r'turn\w*': ('turno', ''),
  r'metr\w*|meters?|esagon\w*': ('distanza', ''),
};
final _dictionary = {
  for (final e in _lexicon.entries) RegExp('^(?:${e.key})\$'): e.value,
};

final class _Signals {
  _Signals(String text) {
    final words = <String>[];
    final safe = text.replaceAll(_formula, ' ').toLowerCase();
    final explicit = <String>{};
    for (final m in _word.allMatches(safe)) {
      if (words.length >= 60) break;
      for (final e in _dictionary.entries) {
        if (!e.key.hasMatch(m[0]!)) continue;
        final (canonical, codes) = e.value;
        words.add(canonical);
        evidence.addAll(codes.split(''));
        if (codes.length == 1) explicit.add(codes);
        break;
      }
    }
    for (var n = 0; n < words.length; n++) {
      if (words[n] != 'recupera') continue;
      // Recovering points of Life is healing. Recovering a reaction or
      // Oculum is not. Drop ambiguous resource types instead of guessing.
      final resource = words
          .skip(n + 1)
          .take(4)
          .where(const {'Vita', 'scudo', 'risorse'}.contains)
          .firstOrNull;
      if (resource == 'Vita') {
        words[n] = 'cura e ripristina';
      } else if (resource != null) {
        words[n] = 'ripristina';
      }
    }
    if (!words.contains('cura') && !words.contains('cura e ripristina')) {
      explicit.remove('C');
      evidence.remove('C');
    }
    if (words.join(' ').contains('non può si sposta')) {
      evidence.add('P');
      final first = words.indexWhere((word) => word == 'si sposta');
      if (first >= 2 &&
          words[first - 2] == 'non' &&
          words[first - 1] == 'può') {
        words.replaceRange(first - 2, first + 1, [
          'vincolo',
          'di',
          'movimento',
        ]);
      }
    }
    if (!RegExp(r'\b(?:non|senza|not|without|cannot)\b').hasMatch(safe)) {
      obvious = explicit.length == 1
          ? explicit.first
          : evidence.length == 1
          ? evidence.first
          : null;
    }
    prompt =
        '<|im_start|>system\nSei il revisore di Oculum. Classifica il primo effetto principale esplicito, non il suo costo o la condizione. Scegli una sola lettera. D = infligge danni o toglie Vita. C = cura o recupera Vita. S = Scudo, parata o riduzione dei danni in arrivo. V = bonus a un tiro o a una statistica. P = penalità, vincolo o perdita di una statistica. M = spostamento o teletrasporto. X = incerto o nessun effetto.<|im_end|>\n<|im_start|>user\n${words.join(' ')}<|im_end|>\n<|im_start|>assistant\n<think>\n\n</think>\n\n';
  }
  late final String prompt;
  final evidence = <String>{};
  String? obvious;
}
