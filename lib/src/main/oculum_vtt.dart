part of '../../main.dart';

// ignore_for_file: invalid_use_of_protected_member, unused_element

const int oculumVttSaveVersion = 2;
const int oculumVttMaxScenes = 200;
const int oculumVttMaxSceneElements = 5000;
const int oculumVttMaxFogOperations = 2000;

class OculumVttBundledMap {
  const OculumVttBundledMap(this.id, this.nameIt, this.nameEn);

  final String id;
  final String nameIt;
  final String nameEn;

  static const double referenceWidth = 640;
  static const double aspectRatio = 1586 / 992;
  static const String _marker = 'oculum-board:';

  bool get isTerritory => id.startsWith('territorio_');
  String get imagePath => '$_marker$id';
  String get assetPath => 'assets/oculum/vtt_maps/$id.webp';
  String name({required bool english}) => english ? nameEn : nameIt;

  static OculumVttBundledMap? fromImagePath(String path) {
    if (!path.startsWith(_marker)) return null;
    for (final map in oculumVttBundledMaps) {
      if (map.imagePath == path) return map;
    }
    return null;
  }

  OculumVttScene createScene({required bool english, required int sortOrder}) {
    final title = name(english: english);
    final scene = OculumVttScene(
      id: oculumVttGenerateId('scene'),
      name: title,
      collectionId: 'oculum-bundled-maps',
      collectionName: english ? 'Battle maps' : 'Mappe di battaglia',
      imagePath: imagePath,
      imageName: title,
      category: english ? 'Battle map' : 'Mappa di battaglia',
      sortOrder: sortOrder,
      gridType: 'hex',
      gridSizePx: isTerritory ? 4 : 14,
      distancePerCell: 2,
      snapToGrid: true,
      showCoordinates: false,
      widthMeters: isTerritory ? 369.6 : 105.6,
      heightMeters: (isTerritory ? 369.6 : 105.6) / aspectRatio,
    );
    // Defaults belong to newly created scenes only. Deserialization must keep
    // the GM's scale, removed walls and custom lights exactly as saved.
    applyOriginalVttFeatures(scene, id);
    applyAtlasVttFeatures(scene, id);
    applyTerritoryVttFeatures(scene, id);
    if (id == 'territorio_foresta_elementale') seedForestRegion(scene);
    return scene;
  }
}

const oculumVttBundledMaps = <OculumVttBundledMap>[
  OculumVttBundledMap(
    'postea_discarica',
    'Discarica solare di Postea',
    'Solar scrapyard of Postea',
  ),
  OculumVttBundledMap(
    'rovine_lunari',
    'Rovine del santuario lunare',
    'Lunar sanctuary ruins',
  ),
  OculumVttBundledMap('dungeon_indaco', 'Dungeon indaco', 'Indigo dungeon'),
  OculumVttBundledMap(
    'oro_marmo_bianco',
    'Dungeon d’oro e marmo bianco',
    'Gold and white marble dungeon',
  ),
  OculumVttBundledMap(
    'pietra_nera',
    'Dungeon di pietra nera',
    'Black stone dungeon',
  ),
  OculumVttBundledMap(
    'radura_elementale',
    'Radura della Foresta Elementale',
    'Elemental Forest clearing',
  ),
  OculumVttBundledMap(
    'mezzano_01',
    'Campi degli Scostubanditi',
    'Scostubanditi fields',
  ),
  OculumVttBundledMap(
    'nuvole_rocciose_01',
    'Nuvole Rocciose · Terrazze di quiete',
    'Rocky Clouds · Quiet terraces',
  ),
  OculumVttBundledMap(
    'nuvole_tempesta_01',
    'Nuvole Rocciose · Ponti della tempesta',
    'Rocky Clouds · Storm bridges',
  ),
  OculumVttBundledMap(
    'affogato_01',
    'Affogato · Barriera del Corallo Cavo',
    'Drowned realm · Hollow Coral Reef',
  ),
  OculumVttBundledMap(
    'sacro_01',
    'Sacro · Cortile del Sole',
    'Sacred realm · Sun courtyard',
  ),
  OculumVttBundledMap(
    'angelico_01',
    'Angelico · Giardini sospesi',
    'Angelic realm · Hanging gardens',
  ),
  OculumVttBundledMap(
    'oblio_01',
    'Oblio · Monumenti spezzati',
    'Oblivion · Broken monuments',
  ),
  OculumVttBundledMap(
    'isole_01',
    'Isole volanti · Porto delle correnti',
    'Flying isles · Port of currents',
  ),
  OculumVttBundledMap(
    'sotterraneo_01',
    'Sotterraneo · Miniera abbandonata',
    'Underground · Abandoned mine',
  ),
  OculumVttBundledMap(
    'sotterraneo_maggiore_01',
    'Sotterraneo maggiore · Abisso delle radici',
    'Greater underground · Abyss of roots',
  ),
  OculumVttBundledMap(
    'demoniaco_01',
    'Demoniaco · Valle della brace',
    'Demonic realm · Ember valley',
  ),
  OculumVttBundledMap(
    'shadow_hell_01',
    'Shadow Hell · Ponte del vuoto',
    'Shadow Hell · Void bridge',
  ),
  OculumVttBundledMap(
    'diabolico_01',
    'Diabolico · Corte delle catene',
    'Devilish realm · Court of chains',
  ),
  OculumVttBundledMap(
    'vero_inferno_01',
    'Vero Inferno · Mare di ossidiana',
    'True Hell · Obsidian sea',
  ),
  OculumVttBundledMap(
    'caramella_01',
    'Caramella · Bosco di zucchero',
    'Candy realm · Sugar woods',
  ),
  OculumVttBundledMap(
    'morti_01',
    'Morti · Cimitero delle anime',
    'Realm of the Dead · Soul cemetery',
  ),
  OculumVttBundledMap(
    'ghiaccio_01',
    'Terre di ghiaccio · Lago ghiacciato',
    'Ice lands · Frozen lake',
  ),
  OculumVttBundledMap(
    'deserto_divoratore_01',
    'Deserto Divoratore · Dune azzurre',
    'Devouring Desert · Azure dunes',
  ),
  OculumVttBundledMap(
    'reame_cristallo_01',
    'Reame Cristallo · Lago luminoso',
    'Crystal realm · Luminous lake',
  ),
  OculumVttBundledMap(
    'orea_zalira_01',
    'Orea Zalira · Giardino delle epoche',
    'Orea Zalira · Garden of ages',
  ),
  OculumVttBundledMap(
    'carne_viva_01',
    'Carne Viva · Soglia della Sutura',
    'Living Flesh · Suture threshold',
  ),
  OculumVttBundledMap(
    'lost_town_alta_01',
    'Lost Town alta · Loggia dei Solari',
    'Upper Lost Town · Solar loggia',
  ),
  OculumVttBundledMap(
    'lost_town_bassa_01',
    'Lost Town bassa · Condotti esausti',
    'Lower Lost Town · Exhaust ducts',
  ),
  OculumVttBundledMap(
    'nuvole_quiete',
    'Nuvole Rocciose · Forzieri nella quiete',
    'Rocky Clouds · Chests in the calm',
  ),
  OculumVttBundledMap(
    'territorio_foresta_elementale',
    'Territorio · Foresta elementale',
    'Territory · Elemental Forest',
  ),
  ...oculumVttTerritories,
];

/// Lightweight scene updates reuse an already transferred image. A new scene,
/// URL, file or embedded image must never retain the previous map by accident.
bool oculumVttKeepReceivedImage({
  required OculumVttScene? previous,
  required OculumVttScene? incoming,
  required bool preserveAsset,
}) =>
    preserveAsset &&
    previous != null &&
    incoming != null &&
    previous.id == incoming.id &&
    previous.imagePath == incoming.imagePath &&
    previous.mapUrl == incoming.mapUrl &&
    previous.imageDataBase64 == incoming.imageDataBase64;

enum OculumVttTool {
  pan,
  select,
  ruler,
  line,
  rectangle,
  circle,
  cone,
  fogReveal,
  fogHide,
  wall,
  halfWall,
  door,
  light,
  note,
  ping,
  trigger,
  erase,
}

double _oculumVttDouble(dynamic value, [double fallback = 0]) {
  final parsed = value is num
      ? value.toDouble()
      : double.tryParse('$value'.replaceAll(',', '.'));
  return parsed != null && parsed.isFinite ? parsed : fallback;
}

int _oculumVttInt(dynamic value, [int fallback = 0]) {
  if (value is num) return value.isFinite ? value.toInt() : fallback;
  return int.tryParse('$value') ?? fallback;
}

bool _oculumVttBool(dynamic value, [bool fallback = false]) {
  if (value is bool) return value;
  final normalized = '$value'.trim().toLowerCase();
  if (normalized == 'true' || normalized == '1' || normalized == 'si') {
    return true;
  }
  if (normalized == 'false' || normalized == '0' || normalized == 'no') {
    return false;
  }
  return fallback;
}

List<Map<String, dynamic>> _oculumVttMapList(
  dynamic raw, {
  int maxItems = oculumVttMaxSceneElements,
}) {
  if (raw is! List) return <Map<String, dynamic>>[];
  return raw
      .whereType<Map>()
      .take(maxItems)
      .map((item) => Map<String, dynamic>.from(item))
      .toList(growable: true);
}

Map<String, dynamic> _oculumVttDeepMap(Map<dynamic, dynamic> source) {
  return Map<String, dynamic>.from(jsonDecode(jsonEncode(source)) as Map);
}

String oculumVttTokenHealthLabel(Map token) {
  final status = '${token['status'] ?? ''}';
  if (status == 'dead' || _oculumVttBool(token['dead'])) return 'Morto';
  if (const {'fled', 'expired'}.contains(status)) return '';
  if (status == 'downed' ||
      _oculumVttBool(token['downed']) ||
      _oculumVttBool(token['defeated'])) {
    return 'A terra';
  }
  if (token.containsKey('currentHp') && token.containsKey('maxHp')) {
    return oculumCombatTokenHealthLabel(token);
  }
  return oculumRealtimePublicHealthLabel(token['healthLabel']);
}

List<Map<String, dynamic>> _oculumVttPublicTokens(
  Iterable<Map<String, dynamic>> tokens,
) => [
  for (final raw in tokens)
    if (_oculumVttBool(raw['visible'], true) && !_oculumVttBool(raw['hidden']))
      _oculumVttPublicToken(raw),
];

Map<String, dynamic> _oculumVttPublicToken(Map<String, dynamic> raw) {
  const privateVitals = {
    'hp',
    'currenthp',
    'maxhp',
    'derivedmaxhp',
    'temphp',
    'temporaryhp',
    'hptemp',
    'hpratio',
    'hppercent',
    'healthratio',
    'healthpercent',
    'shield',
    'shieldhp',
    'scudo',
    'oculumshield',
    'shieldoculum',
    'scudooculum',
    'criticalshield',
    'scudocritico',
    'oculum',
    'currentoculum',
    'maxoculum',
    'larvalbroodhp',
    'larvalbroodmaxhp',
    'currentpower',
    'totalpower',
    'derivedtotalpower',
    'potenzaattuale',
    'potenzatotale',
  };
  final label = oculumVttTokenHealthLabel(raw);
  final token = _oculumVttDeepMap(raw)..remove('healthLabel');
  token.removeWhere((key, _) {
    final lower = key.toLowerCase().replaceAll('_', '');
    return lower.contains('private') ||
        lower == 'masternotes' ||
        lower == 'falleneyetokenid' ||
        lower == 'monsterbooksourceid' ||
        lower == 'monsterbookid' ||
        (lower == 'spriteassetpath' && !oculumMapArtAllowed(token[key])) ||
        privateVitals.contains(lower);
  });
  if (label.isNotEmpty) token['healthLabel'] = label;
  return token;
}

Map<String, List<Map<String, dynamic>>> _oculumVttFogLayers(dynamic raw) {
  if (raw is! Map) {
    return <String, List<Map<String, dynamic>>>{
      'party': <Map<String, dynamic>>[],
    };
  }
  final result = <String, List<Map<String, dynamic>>>{};
  for (final entry in raw.entries.take(128)) {
    final key = '${entry.key}'.trim();
    if (key.isEmpty) continue;
    result[key] = _oculumVttMapList(
      entry.value,
      maxItems: oculumVttMaxFogOperations,
    );
  }
  result.putIfAbsent('party', () => <Map<String, dynamic>>[]);
  return result;
}

String oculumVttGenerateId(String prefix) {
  return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_'
      '${Random().nextInt(0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
}

class OculumVttPoint {
  const OculumVttPoint(this.x, this.y);

  final double x;
  final double y;

  factory OculumVttPoint.fromJson(dynamic raw) {
    if (raw is List && raw.length >= 2) {
      return OculumVttPoint(
        _oculumVttDouble(raw[0]).clamp(0.0, 1.0).toDouble(),
        _oculumVttDouble(raw[1]).clamp(0.0, 1.0).toDouble(),
      );
    }
    if (raw is Map) {
      return OculumVttPoint(
        _oculumVttDouble(raw['x']).clamp(0.0, 1.0).toDouble(),
        _oculumVttDouble(raw['y']).clamp(0.0, 1.0).toDouble(),
      );
    }
    return const OculumVttPoint(0.5, 0.5);
  }

  List<double> toJson() => <double>[x, y];

  Offset toOffset(Size size) => Offset(x * size.width, y * size.height);

  static OculumVttPoint fromOffset(Offset point, Size size) {
    return OculumVttPoint(
      (point.dx / max(1.0, size.width)).clamp(0.0, 1.0).toDouble(),
      (point.dy / max(1.0, size.height)).clamp(0.0, 1.0).toDouble(),
    );
  }
}

class OculumVttScene {
  OculumVttScene({
    required this.id,
    required this.name,
    required this.collectionId,
    required this.collectionName,
    this.imagePath = '',
    this.imageName = '',
    this.imageDataBase64 = '',
    this.mapUrl = '',
    this.notes = '',
    this.description = '',
    this.category = '',
    this.levelName = '',
    this.tags = const <String>[],
    this.archived = false,
    this.isPrimary = false,
    this.visibleToPlayers = true,
    this.fogEnabled = false,
    this.gridType = 'none',
    this.gridSizePx = 64,
    this.distancePerCell = 1,
    this.distanceUnit = 'm',
    this.diagonalRule = 'euclidean',
    this.snapToGrid = false,
    this.showGrid = true,
    this.showCoordinates = true,
    this.lockAspectRatio = true,
    this.rotationDegrees = 0,
    this.widthMeters = 30,
    this.heightMeters = 20,
    this.sortOrder = 0,
    this.revision = 0,
    String? updatedAt,
    List<Map<String, dynamic>>? tokens,
    List<Map<String, dynamic>>? drawings,
    List<Map<String, dynamic>>? walls,
    List<Map<String, dynamic>>? lights,
    List<Map<String, dynamic>>? triggers,
    Map<String, List<Map<String, dynamic>>>? fogLayers,
    Map<String, dynamic>? sharedData,
    Map<String, dynamic>? extra,
  }) : updatedAt = updatedAt ?? DateTime.now().toIso8601String(),
       tokens = tokens ?? <Map<String, dynamic>>[],
       drawings = drawings ?? <Map<String, dynamic>>[],
       walls = walls ?? <Map<String, dynamic>>[],
       lights = lights ?? <Map<String, dynamic>>[],
       triggers = triggers ?? <Map<String, dynamic>>[],
       fogLayers =
           fogLayers ??
           <String, List<Map<String, dynamic>>>{
             'party': <Map<String, dynamic>>[],
           },
       sharedData = sharedData ?? <String, dynamic>{},
       extra = extra ?? <String, dynamic>{};

  static const Set<String> _knownKeys = <String>{
    'id',
    'name',
    'collectionId',
    'collectionName',
    'imagePath',
    'imageName',
    'imageDataBase64',
    'mapUrl',
    'notes',
    'description',
    'category',
    'levelName',
    'tags',
    'archived',
    'isPrimary',
    'visibleToPlayers',
    'fogEnabled',
    'gridType',
    'gridSizePx',
    'distancePerCell',
    'distanceUnit',
    'diagonalRule',
    'snapToGrid',
    'showGrid',
    'showCoordinates',
    'lockAspectRatio',
    'rotationDegrees',
    'widthMeters',
    'heightMeters',
    'sortOrder',
    'revision',
    'updatedAt',
    'tokens',
    'drawings',
    'walls',
    'lights',
    'triggers',
    'fogLayers',
    'sharedData',
  };

  String id;
  String name;
  String collectionId;
  String collectionName;
  String imagePath;
  String imageName;
  String imageDataBase64;
  String mapUrl;
  String notes;
  String description;
  String category;
  String levelName;
  List<String> tags;
  bool archived;
  bool isPrimary;
  bool visibleToPlayers;
  bool fogEnabled;
  String gridType;
  double gridSizePx;
  double distancePerCell;
  String distanceUnit;
  String diagonalRule;
  bool snapToGrid;
  // Hiding the overlay must not change distances, movement or snap.
  bool showGrid;
  bool get gridVisible => showGrid && gridType != 'none';
  bool showCoordinates;
  bool lockAspectRatio;
  double rotationDegrees;
  double widthMeters;
  double heightMeters;
  int sortOrder;
  int revision;
  String updatedAt;
  List<Map<String, dynamic>> tokens;
  List<Map<String, dynamic>> drawings;
  List<Map<String, dynamic>> walls;
  List<Map<String, dynamic>> lights;
  List<Map<String, dynamic>> triggers;
  Map<String, List<Map<String, dynamic>>> fogLayers;
  Map<String, dynamic> sharedData;
  Map<String, dynamic> extra;

  OculumVttBundledMap? get bundledMap =>
      OculumVttBundledMap.fromImagePath(imagePath);

  // Local layout only. A custom scene follows its viewport on this device.
  Size? lastLocalBoardSize;

  Size boardSizeForViewport(Size viewport) {
    if (bundledMap == null) return viewport;
    final width = min(
      viewport.width,
      viewport.height * OculumVttBundledMap.aspectRatio,
    );
    return Size(width, width / OculumVttBundledMap.aspectRatio);
  }

  double gridCellSizeForViewport(double width) {
    final cell = gridSizePx
        .clamp(bundledMap?.isTerritory == true ? 4.0 : 12.0, 512.0)
        .toDouble();
    return bundledMap == null || !width.isFinite || width <= 0
        ? cell
        : cell * width / OculumVttBundledMap.referenceWidth;
  }

  double tokenSizeForViewport(double storedSize, double width) {
    if (bundledMap == null) return storedSize;
    final sizeInCells = (storedSize / 64).clamp(0.5, 1.7);
    return max(
      bundledMap?.isTerritory == true ? 1.0 : 6.0,
      gridCellSizeForViewport(width) * 0.8 * sizeInCells,
    );
  }

  // Millimetres are in world space. InteractiveViewer applies zoom once
  // to the entire board, including tokens and effects.
  double get _mapWidthMm =>
      (widthMeters.isFinite ? widthMeters.clamp(1.0, 5000.0) : 30.0) * 1000;

  int get maxTokenMm {
    final height = heightMeters.isFinite ? heightMeters.clamp(1.0, 5000.0) : 20.0;
    return min(_mapWidthMm, height * 1000).floor();
  }

  int? tokenSizeMm(Map token) {
    final mm = _oculumVttDouble(token['sizeMm']);
    if (!mm.isFinite || mm < 1) return null;
    return min(mm, maxTokenMm).round();
  }

  double tokenDiameterForViewport(Map token, double width, {double fallback = 64}) {
    if (!width.isFinite || width <= 0) return 0;
    final mm = tokenSizeMm(token);
    if (mm != null) return width * mm / _mapWidthMm;
    final raw = _oculumVttDouble(token['size']);
    final size = raw.isFinite && raw > 0 ? raw : fallback;
    return tokenSizeForViewport(size.clamp(24.0, 240.0), width);
  }

  double tokenHitSize(Map token, double size, double width) {
    if (tokenSizeMm(token) == null) return size;
    // The target expands with zoom. Keep its extra padding inside one row.
    final cell = gridCellSizeForViewport(width);
    final pitch = gridType == 'hex' ? cell * .75 : cell;
    return max(size, min(6.0, pitch));
  }

  // Reading the editor must never migrate an old pixel size on its own.
  int tokenEditorMm(Map token, {double fallback = 64}) {
    final mm = tokenSizeMm(token);
    if (mm != null) return mm;
    final visible = lastLocalBoardSize?.width ?? 0.0;
    final width = visible.isFinite && visible > 0
        ? visible
        : OculumVttBundledMap.referenceWidth;
    final pixels = tokenDiameterForViewport(token, width, fallback: fallback);
    return (pixels * _mapWidthMm / width).clamp(1, maxTokenMm).round();
  }

  void resizeTokenByStep(Map<String, dynamic> token, double delta, {double fallback = 64}) {
    if (!delta.isFinite || delta == 0) return;
    final mm = tokenSizeMm(token);
    if (mm != null) {
      final step = (mm * delta.abs() / 64).clamp(1, maxTokenMm).round();
      token['sizeMm'] = (mm + delta.sign * step).clamp(1, maxTokenMm).round();
      return;
    }
    final size = _oculumVttDouble(token['size']);
    final current = size.isFinite && size > 0 ? size : fallback;
    token['size'] = (current + delta).clamp(24.0, 240.0);
  }

  factory OculumVttScene.empty({
    String name = 'Scena principale',
    String collectionName = 'Luogo principale',
  }) {
    final collectionId = oculumVttGenerateId('place');
    return OculumVttScene(
      id: oculumVttGenerateId('scene'),
      name: name,
      collectionId: collectionId,
      collectionName: collectionName,
      isPrimary: true,
    );
  }

  factory OculumVttScene.fromJson(dynamic raw) {
    if (raw is! Map) return OculumVttScene.empty();
    final json = Map<String, dynamic>.from(raw);
    final id = '${json['id'] ?? ''}'.trim();
    final collectionId = '${json['collectionId'] ?? ''}'.trim();
    final safeGrid = switch ('${json['gridType'] ?? 'none'}') {
      'square' => 'square',
      'hex' => 'hex',
      _ => 'none',
    };
    final safeUnit = switch ('${json['distanceUnit'] ?? 'm'}') {
      'cm' => 'cm',
      'km' => 'km',
      'cells' => 'cells',
      _ => 'm',
    };
    final safeDiagonal = switch ('${json['diagonalRule'] ?? 'euclidean'}') {
      'chebyshev' => 'chebyshev',
      'manhattan' => 'manhattan',
      'alternating' => 'alternating',
      _ => 'euclidean',
    };
    final extra = <String, dynamic>{};
    for (final entry in json.entries) {
      if (!_knownKeys.contains(entry.key)) extra[entry.key] = entry.value;
    }
    return OculumVttScene(
      id: id.isEmpty ? oculumVttGenerateId('scene') : id,
      name: '${json['name'] ?? 'Scena'}'.trim().isEmpty
          ? 'Scena'
          : '${json['name']}'.trim(),
      collectionId: collectionId.isEmpty
          ? oculumVttGenerateId('place')
          : collectionId,
      collectionName: '${json['collectionName'] ?? 'Luogo'}'.trim().isEmpty
          ? 'Luogo'
          : '${json['collectionName']}'.trim(),
      imagePath: '${json['imagePath'] ?? ''}',
      imageName: '${json['imageName'] ?? ''}',
      imageDataBase64: '${json['imageDataBase64'] ?? ''}',
      mapUrl: '${json['mapUrl'] ?? ''}',
      notes: '${json['notes'] ?? ''}',
      description: '${json['description'] ?? ''}',
      category: '${json['category'] ?? ''}',
      levelName: '${json['levelName'] ?? ''}',
      tags: (json['tags'] is List ? json['tags'] as List : const <dynamic>[])
          .map((tag) => '$tag'.trim())
          .where((tag) => tag.isNotEmpty)
          .take(40)
          .toSet()
          .toList(growable: true),
      archived: _oculumVttBool(json['archived']),
      isPrimary: _oculumVttBool(json['isPrimary']),
      visibleToPlayers: _oculumVttBool(json['visibleToPlayers'], true),
      fogEnabled: _oculumVttBool(json['fogEnabled']),
      gridType: safeGrid,
      gridSizePx: _oculumVttDouble(json['gridSizePx'], 64)
          .clamp(
            OculumVttBundledMap.fromImagePath(
                      '${json["imagePath"] ?? ""}',
                    )?.isTerritory ==
                    true
                ? 4.0
                : 12.0,
            512.0,
          )
          .toDouble(),
      distancePerCell: _oculumVttDouble(
        json['distancePerCell'],
        1,
      ).clamp(0.001, 100000.0).toDouble(),
      distanceUnit: safeUnit,
      diagonalRule: safeDiagonal,
      snapToGrid: _oculumVttBool(json['snapToGrid']),
      showGrid: _oculumVttBool(json['showGrid'], true),
      showCoordinates: _oculumVttBool(json['showCoordinates'], true),
      lockAspectRatio: _oculumVttBool(json['lockAspectRatio'], true),
      rotationDegrees: _oculumVttDouble(
        json['rotationDegrees'],
      ).clamp(-180.0, 180.0).toDouble(),
      widthMeters: _oculumVttDouble(
        json['widthMeters'],
        30,
      ).clamp(1.0, 1000000.0).toDouble(),
      heightMeters: _oculumVttDouble(
        json['heightMeters'],
        20,
      ).clamp(1.0, 1000000.0).toDouble(),
      sortOrder: _oculumVttInt(json['sortOrder']),
      revision: max(0, _oculumVttInt(json['revision'])),
      updatedAt: '${json['updatedAt'] ?? DateTime.now().toIso8601String()}',
      tokens: _oculumVttMapList(json['tokens'], maxItems: 1000),
      drawings: _oculumVttMapList(json['drawings']),
      walls: _oculumVttMapList(json['walls']),
      lights: _oculumVttMapList(json['lights']),
      triggers: _oculumVttMapList(json['triggers']),
      fogLayers: _oculumVttFogLayers(json['fogLayers']),
      sharedData: json['sharedData'] is Map
          ? Map<String, dynamic>.from(json['sharedData'] as Map)
          : <String, dynamic>{},
      extra: extra,
    );
  }

  factory OculumVttScene.fromLegacy(Map<String, dynamic> legacy) {
    final scene = OculumVttScene.empty(
      name: '${legacy['mapImageName'] ?? ''}'.trim().isEmpty
          ? 'Scena principale'
          : '${legacy['mapImageName']}'.trim(),
    );
    scene.imagePath = '${legacy['mapImagePath'] ?? ''}';
    scene.imageName = '${legacy['mapImageName'] ?? ''}';
    scene.imageDataBase64 = '${legacy['mapImageDataBase64'] ?? ''}';
    scene.mapUrl = '${legacy['mapUrl'] ?? ''}';
    scene.notes = '${legacy['mapNotes'] ?? ''}';
    scene.widthMeters = _oculumVttDouble(
      legacy['mapWidthMeters'],
      30,
    ).clamp(1.0, 1000000.0).toDouble();
    scene.heightMeters = _oculumVttDouble(
      legacy['mapHeightMeters'],
      20,
    ).clamp(1.0, 1000000.0).toDouble();
    scene.tokens = _oculumVttMapList(legacy['localMapTokens'], maxItems: 1000);
    // Keep only the known map options from a pre-scene campaign. Never copy
    // the whole campaign into sharedData, which can be sent to players.
    scene.sharedData.addAll(<String, dynamic>{
      for (final key in const [
        'mapMode',
        'mapSaveSession',
        'mapSessionChoiceAsked',
        'mapPlayersCanManageOwnToken',
        'mapTokenSize',
        'mapFreeTokenMovement',
        'mapTokenSheetIndex',
      ])
        if (legacy[key] is String || legacy[key] is num || legacy[key] is bool)
          key: legacy[key],
    });
    return scene;
  }

  OculumVttScene duplicate({String? newName}) {
    final copy = OculumVttScene.fromJson(toJson());
    copy.id = oculumVttGenerateId('scene');
    copy.name = newName ?? '$name - copia';
    copy.isPrimary = false;
    copy.revision = 0;
    copy.updatedAt = DateTime.now().toIso8601String();
    return copy;
  }

  void touch() {
    revision++;
    updatedAt = DateTime.now().toIso8601String();
  }

  Map<String, dynamic> toJson({bool includePrivate = true}) {
    final result = <String, dynamic>{
      // Preserve future fields in saves. Unknown data has no sharing policy.
      if (includePrivate) ...extra,
      'id': id,
      'name': name,
      'collectionId': collectionId,
      'collectionName': collectionName,
      'imagePath': includePrivate ? imagePath : bundledMap?.imagePath ?? '',
      'imageName': imageName,
      'imageDataBase64': includePrivate ? imageDataBase64 : '',
      'mapUrl': mapUrl,
      'notes': includePrivate ? notes : '',
      'description': description,
      'category': category,
      'levelName': levelName,
      'tags': tags,
      'archived': archived,
      'isPrimary': isPrimary,
      'visibleToPlayers': visibleToPlayers,
      'fogEnabled': fogEnabled,
      'gridType': gridType,
      'gridSizePx': gridSizePx,
      'distancePerCell': distancePerCell,
      'distanceUnit': distanceUnit,
      'diagonalRule': diagonalRule,
      'snapToGrid': snapToGrid,
      'showGrid': showGrid,
      'showCoordinates': showCoordinates,
      'lockAspectRatio': lockAspectRatio,
      'rotationDegrees': rotationDegrees,
      'widthMeters': widthMeters,
      'heightMeters': heightMeters,
      'sortOrder': sortOrder,
      'revision': revision,
      'updatedAt': updatedAt,
      'tokens': includePrivate
          ? tokens.map(_oculumVttDeepMap).toList(growable: false)
          : _oculumVttPublicTokens(tokens),
      'drawings': [
        for (final drawing in drawings)
          if (includePrivate || _oculumVttBool(drawing['visibleToPlayers'], true))
            _oculumVttDeepMap(drawing),
      ],
      'walls': walls.map(_oculumVttDeepMap).toList(growable: false),
      'lights': [
        for (final light in lights)
          if (includePrivate || _oculumVttBool(light['visibleToPlayers'], true))
            _oculumVttDeepMap(light),
      ],
      'triggers': includePrivate
          ? triggers.map(_oculumVttDeepMap).toList(growable: false)
          : const <Map<String, dynamic>>[],
      'fogLayers': <String, dynamic>{
        for (final entry in fogLayers.entries)
          if (includePrivate || entry.key == 'party')
            entry.key: entry.value.map(_oculumVttDeepMap).toList(growable: false),
      },
      'sharedData': _oculumVttDeepMap(sharedData),
    };
    if (!includePrivate) {
      result['sharedData'] = <String, dynamic>{
        for (final entry in sharedData.entries)
          if (!entry.key.toLowerCase().contains('private'))
            entry.key: entry.value,
      };
    }
    return result;
  }
}

class OculumVttState {
  OculumVttState({
    required this.activeSceneId,
    required this.scenes,
    Map<String, bool>? modules,
    Map<String, Map<String, bool>>? permissions,
    this.graphicsQuality = 'medium',
    this.masterBypassCollisions = true,
    List<Map<String, dynamic>>? collections,
    Map<String, dynamic>? extra,
  }) : modules = modules ?? defaultModules(),
       permissions = permissions ?? defaultPermissions(),
       collections = collections ?? <Map<String, dynamic>>[],
       extra = extra ?? <String, dynamic>{} {
    normalize();
  }

  static const Set<String> _knownKeys = <String>{
    'version',
    'activeSceneId',
    'scenes',
    'modules',
    'permissions',
    'graphicsQuality',
    'masterBypassCollisions',
    'collections',
  };

  String activeSceneId;
  List<OculumVttScene> scenes;
  Map<String, bool> modules;
  Map<String, Map<String, bool>> permissions;
  String graphicsQuality;
  bool masterBypassCollisions;
  List<Map<String, dynamic>> collections;
  Map<String, dynamic> extra;

  static Map<String, bool> defaultModules() => <String, bool>{
    'advanced_measurement': true,
    'fog': true,
    'dynamic_vision': false,
    'walls_doors': true,
    'initiative': true,
    'combat': true,
    'conditions': true,
    'areas': true,
    'ping': true,
    'annotations': true,
    'lights': true,
    'triggers': true,
    'ambient_audio': false,
    'random_tables': false,
    'calendar_weather': false,
  };

  static Map<String, Map<String, bool>> defaultPermissions() {
    const all = <String, bool>{
      'view': true,
      'tokens': true,
      'doors': true,
      'sheets': true,
      'stats': true,
      'notes': true,
      'chat': true,
      'rolls': true,
      'scene': true,
      'map': true,
      'audio': true,
      'ping': true,
      'tools': true,
      'bestiary': true,
      'manual': true,
      'secret_images': true,
    };
    return <String, Map<String, bool>>{
      'master': Map<String, bool>.from(all),
      'co_master': Map<String, bool>.from(all),
      'player': <String, bool>{
        ...all,
        'doors': false,
        'scene': false,
        'map': false,
        'audio': false,
        'bestiary': false,
        'secret_images': false,
      },
      'observer': <String, bool>{
        ...all,
        'tokens': false,
        'doors': false,
        'sheets': false,
        'stats': false,
        'notes': false,
        'chat': false,
        'rolls': false,
        'scene': false,
        'map': false,
        'audio': false,
        'ping': false,
        'bestiary': false,
        'secret_images': false,
      },
    };
  }

  factory OculumVttState.empty() {
    final scene = OculumVttScene.empty();
    return OculumVttState(
      activeSceneId: scene.id,
      scenes: <OculumVttScene>[scene],
    );
  }

  factory OculumVttState.fromJson(dynamic raw, {Map<String, dynamic>? legacy}) {
    if (raw is! Map) {
      final scene = OculumVttScene.fromLegacy(legacy ?? <String, dynamic>{});
      return OculumVttState(
        activeSceneId: scene.id,
        scenes: <OculumVttScene>[scene],
      );
    }
    final json = Map<String, dynamic>.from(raw);
    final sceneRaw = json['scenes'];
    final scenes = (sceneRaw is List ? sceneRaw : const <dynamic>[])
        .take(oculumVttMaxScenes)
        .map(OculumVttScene.fromJson)
        .toList(growable: true);
    if (scenes.isEmpty) {
      scenes.add(OculumVttScene.fromLegacy(legacy ?? <String, dynamic>{}));
    }

    final modules = defaultModules();
    if (json['modules'] is Map) {
      for (final entry in (json['modules'] as Map).entries) {
        modules['${entry.key}'] = _oculumVttBool(entry.value);
      }
    }

    final permissions = defaultPermissions();
    if (json['permissions'] is Map) {
      for (final roleEntry in (json['permissions'] as Map).entries) {
        if (roleEntry.value is! Map) continue;
        final role = '${roleEntry.key}';
        final current = <String, bool>{...?permissions[role]};
        for (final permission in (roleEntry.value as Map).entries) {
          current['${permission.key}'] = _oculumVttBool(permission.value);
        }
        permissions[role] = current;
      }
    }

    final extra = <String, dynamic>{};
    for (final entry in json.entries) {
      if (!_knownKeys.contains(entry.key)) extra[entry.key] = entry.value;
    }
    return OculumVttState(
      activeSceneId: '${json['activeSceneId'] ?? ''}',
      scenes: scenes,
      modules: modules,
      permissions: permissions,
      graphicsQuality: '${json['graphicsQuality'] ?? 'medium'}',
      masterBypassCollisions: _oculumVttBool(
        json['masterBypassCollisions'],
        true,
      ),
      collections: _oculumVttMapList(
        json['collections'],
        maxItems: oculumVttMaxScenes,
      ),
      extra: extra,
    );
  }

  OculumVttScene get activeScene {
    return scenes.firstWhere(
      (scene) => scene.id == activeSceneId,
      orElse: () => scenes.first,
    );
  }

  void normalize() {
    if (scenes.isEmpty) scenes.add(OculumVttScene.empty());
    if (scenes.length > oculumVttMaxScenes) {
      scenes.removeRange(oculumVttMaxScenes, scenes.length);
    }
    final seenIds = <String>{};
    for (final scene in scenes) {
      if (scene.id.isEmpty || !seenIds.add(scene.id)) {
        scene.id = oculumVttGenerateId('scene');
        seenIds.add(scene.id);
      }
    }
    if (!seenIds.contains(activeSceneId)) {
      final visible = scenes.where((scene) => !scene.archived);
      activeSceneId = (visible.isEmpty ? scenes.first : visible.first).id;
    }
    if (!const <String>{'low', 'medium', 'high'}.contains(graphicsQuality)) {
      graphicsQuality = 'medium';
    }
    for (final entry in defaultModules().entries) {
      modules.putIfAbsent(entry.key, () => entry.value);
    }
    for (final entry in defaultPermissions().entries) {
      permissions.putIfAbsent(
        entry.key,
        () => Map<String, bool>.from(entry.value),
      );
    }
    _rebuildCollections();
  }

  void _rebuildCollections() {
    final byId = <String, Map<String, dynamic>>{
      for (final collection in collections)
        if ('${collection['id'] ?? ''}'.isNotEmpty)
          '${collection['id']}': Map<String, dynamic>.from(collection),
    };
    for (final scene in scenes) {
      byId.putIfAbsent(
        scene.collectionId,
        () => <String, dynamic>{
          'id': scene.collectionId,
          'name': scene.collectionName,
          'description': '',
          'tags': <String>[],
          'archived': false,
          'primarySceneId': scene.isPrimary ? scene.id : '',
          'sharedData': <String, dynamic>{},
        },
      );
      final collection = byId[scene.collectionId]!;
      if ('${collection['name'] ?? ''}'.trim().isEmpty) {
        collection['name'] = scene.collectionName;
      }
      if (scene.isPrimary) collection['primarySceneId'] = scene.id;
    }
    collections = byId.values.toList(growable: true);
  }

  Map<String, dynamic> toJson() {
    normalize();
    return <String, dynamic>{
      ...extra,
      'version': oculumVttSaveVersion,
      'activeSceneId': activeSceneId,
      'scenes': scenes.map((scene) => scene.toJson()).toList(growable: false),
      'modules': modules,
      'permissions': permissions,
      'graphicsQuality': graphicsQuality,
      'masterBypassCollisions': masterBypassCollisions,
      'collections': collections.map(_oculumVttDeepMap).toList(growable: false),
    };
  }
}

double oculumVttDistanceCells(
  Offset start,
  Offset end, {
  required String gridType,
  required double cellSize,
  String diagonalRule = 'euclidean',
}) {
  final safeCell = cellSize.isFinite && cellSize > 0 ? cellSize : 1.0;
  final dx = (end.dx - start.dx).abs() / safeCell;
  final dy = (end.dy - start.dy).abs() / safeCell;
  if (gridType == 'hex') {
    final radius = safeCell / 2;
    final delta = end - start;
    final dq = (sqrt(3) * delta.dx - delta.dy) / (3 * radius);
    final dr = 2 * delta.dy / (3 * radius);
    final ds = -dq - dr;
    return max(dq.abs(), max(dr.abs(), ds.abs()));
  }
  if (gridType != 'square') return sqrt(dx * dx + dy * dy);
  return switch (diagonalRule) {
    'chebyshev' => max(dx, dy),
    'manhattan' => dx + dy,
    'alternating' => min(dx, dy) * 1.5 + (dx - dy).abs(),
    _ => sqrt(dx * dx + dy * dy),
  };
}

double oculumVttDistance(
  Offset start,
  Offset end, {
  required String gridType,
  required double cellSize,
  required double distancePerCell,
  String diagonalRule = 'euclidean',
}) {
  return oculumVttDistanceCells(
        start,
        end,
        gridType: gridType,
        cellSize: cellSize,
        diagonalRule: diagonalRule,
      ) *
      max(0.001, distancePerCell);
}

double oculumVttBoundaryTranslationScale({
  required double x,
  required double y,
  required Offset delta,
  required double canvasWidth,
  required double canvasHeight,
}) {
  final safeWidth = max(1.0, canvasWidth);
  final safeHeight = max(1.0, canvasHeight);
  final safeX = x.clamp(0.0, 1.0);
  final safeY = y.clamp(0.0, 1.0);
  var scale = 1.0;

  if (delta.dx > 0) {
    scale = min(scale, ((1 - safeX) * safeWidth) / delta.dx);
  } else if (delta.dx < 0) {
    scale = min(scale, (safeX * safeWidth) / -delta.dx);
  }
  if (delta.dy > 0) {
    scale = min(scale, ((1 - safeY) * safeHeight) / delta.dy);
  } else if (delta.dy < 0) {
    scale = min(scale, (safeY * safeHeight) / -delta.dy);
  }

  return scale.clamp(0.0, 1.0).toDouble();
}

double oculumVttDistanceMetersForDelta(
  Offset delta, {
  required double canvasWidth,
  required double canvasHeight,
  required double mapWidthMeters,
  required double mapHeightMeters,
}) {
  final dxMeters = delta.dx / max(1.0, canvasWidth) * max(0.0, mapWidthMeters);
  final dyMeters =
      delta.dy / max(1.0, canvasHeight) * max(0.0, mapHeightMeters);
  return sqrt(dxMeters * dxMeters + dyMeters * dyMeters);
}

double oculumVttMovementTranslationScale(
  Offset delta, {
  required double remainingMeters,
  required double canvasWidth,
  required double canvasHeight,
  required double mapWidthMeters,
  required double mapHeightMeters,
}) {
  if (remainingMeters.isInfinite) return 1;
  if (remainingMeters <= 0) return 0;
  final requestedMeters = oculumVttDistanceMetersForDelta(
    delta,
    canvasWidth: canvasWidth,
    canvasHeight: canvasHeight,
    mapWidthMeters: mapWidthMeters,
    mapHeightMeters: mapHeightMeters,
  );
  if (requestedMeters <= 0) return 1;
  return (remainingMeters / requestedMeters).clamp(0.0, 1.0).toDouble();
}

Offset oculumVttSnapPoint(
  Offset point, {
  required String gridType,
  required double cellSize,
}) {
  final safeCell = cellSize.isFinite && cellSize > 0 ? cellSize : 1.0;
  if (gridType == 'hex') {
    final radius = safeCell / 2;
    final x = (sqrt(3) * point.dx - point.dy) / (3 * radius);
    final z = 2 * point.dy / (3 * radius);
    final y = -x - z;
    var rx = x.roundToDouble();
    var ry = y.roundToDouble();
    var rz = z.roundToDouble();
    final xDiff = (rx - x).abs();
    final yDiff = (ry - y).abs();
    final zDiff = (rz - z).abs();
    if (xDiff > yDiff && xDiff > zDiff) {
      rx = -ry - rz;
    } else if (yDiff > zDiff) {
      ry = -rx - rz;
    } else {
      rz = -rx - ry;
    }
    return Offset(radius * sqrt(3) * (rx + rz / 2), radius * 1.5 * rz);
  }
  if (gridType != 'square') return point;
  return Offset(
    (point.dx / safeCell).round() * safeCell,
    (point.dy / safeCell).round() * safeCell,
  );
}

/// The Master validates the straight segment of the final packet, not each
/// intermediate drag event. Keep the local preview on the same side of walls.
Offset oculumVttRemoteDrop({
  required Offset origin,
  required Offset end,
  required Size board,
  required OculumVttScene scene,
  required bool wallsEnabled,
  Map<String, dynamic>? token,
}) {
  if (board.isEmpty || origin == end) return origin;
  bool blocked(Offset a, Offset b) =>
      wallsEnabled && oculumVttMovementBlocked(a, b, scene.walls, token: token);
  if (blocked(origin, end)) return origin;
  if (!scene.snapToGrid || scene.gridType == 'none') return end;
  final snap = oculumVttSnapPoint(
    Offset(end.dx * board.width, end.dy * board.height),
    gridType: scene.gridType,
    cellSize: scene.gridCellSizeForViewport(board.width),
  );
  final target = Offset(
    (snap.dx / board.width).clamp(0, 1),
    (snap.dy / board.height).clamp(0, 1),
  );
  return blocked(end, target) || blocked(origin, target) ? end : target;
}

double _oculumVttCross(Offset a, Offset b, Offset c) {
  return (b.dx - a.dx) * (c.dy - a.dy) - (b.dy - a.dy) * (c.dx - a.dx);
}

bool _oculumVttPointOnSegment(Offset a, Offset b, Offset point) {
  const epsilon = 0.000001;
  return point.dx >= min(a.dx, b.dx) - epsilon &&
      point.dx <= max(a.dx, b.dx) + epsilon &&
      point.dy >= min(a.dy, b.dy) - epsilon &&
      point.dy <= max(a.dy, b.dy) + epsilon &&
      _oculumVttCross(a, b, point).abs() <= epsilon;
}

bool oculumVttSegmentsIntersect(Offset a1, Offset a2, Offset b1, Offset b2) {
  final d1 = _oculumVttCross(a1, a2, b1);
  final d2 = _oculumVttCross(a1, a2, b2);
  final d3 = _oculumVttCross(b1, b2, a1);
  final d4 = _oculumVttCross(b1, b2, a2);
  if (((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) &&
      ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0))) {
    return true;
  }
  return (d1.abs() <= 0.000001 && _oculumVttPointOnSegment(a1, a2, b1)) ||
      (d2.abs() <= 0.000001 && _oculumVttPointOnSegment(a1, a2, b2)) ||
      (d3.abs() <= 0.000001 && _oculumVttPointOnSegment(b1, b2, a1)) ||
      (d4.abs() <= 0.000001 && _oculumVttPointOnSegment(b1, b2, a2));
}

bool oculumVttMovementBlocked(
  Offset start,
  Offset end,
  Iterable<Map<String, dynamic>> walls, {
  Map<String, dynamic>? token,
}) {
  final elevation = _oculumVttDouble(token?['elevationMeters']);
  final airborne = elevation.isFinite && elevation > 0;
  for (final wall in walls) {
    final kind = wall['type'] ?? 'wall';
    if (airborne &&
        (kind == 'halfWall' ||
            (kind == 'wall' && _oculumVttBool(wall['halfHeight'])))) {
      continue;
    }
    if (!_oculumVttBool(wall['blocksMovement'], true)) continue;
    if ('${wall['type'] ?? 'wall'}' == 'door' && _oculumVttBool(wall['open'])) {
      continue;
    }
    final a = OculumVttPoint.fromJson(wall['a']).toOffset(const Size(1, 1));
    final b = OculumVttPoint.fromJson(wall['b']).toOffset(const Size(1, 1));
    if (oculumVttSegmentsIntersect(start, end, a, b)) return true;
  }
  return false;
}

class OculumVttAssetAssembler {
  OculumVttAssetAssembler({required this.assetId, required int chunkCount})
    : chunkCount = chunkCount.clamp(1, 1024),
      _chunks = List<String?>.filled(chunkCount.clamp(1, 1024), null);

  final String assetId;
  final int chunkCount;
  final List<String?> _chunks;
  int _received = 0;

  int get received => _received;
  bool get isComplete => _received == chunkCount;
  double get progress => chunkCount == 0 ? 0 : _received / chunkCount;

  bool addChunk(int index, String data) {
    if (index < 0 || index >= chunkCount || data.length > 32768) return false;
    if (_chunks[index] != null) return false;
    _chunks[index] = data;
    _received++;
    return true;
  }

  Uint8List? completeBytes() {
    if (!isComplete) return null;
    final encoded = _chunks.join();
    if (encoded.length > 24 * 1024 * 1024) return null;
    try {
      return base64Decode(encoded);
    } catch (_) {
      return null;
    }
  }
}

int _oculumVttStableBytesHash(Uint8List bytes) {
  var hash = 0x811C9DC5;
  for (final byte in bytes) {
    hash ^= byte;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash;
}

Map<String, dynamic> prepareOculumVttSharedImage(Map<String, dynamic> input) {
  final rawBytes = input['bytes'];
  if (rawBytes is! Uint8List || rawBytes.isEmpty) return <String, dynamic>{};
  final decoded = img.decodeImage(rawBytes);
  if (decoded == null) return <String, dynamic>{};
  final maxDimension = _oculumVttInt(
    input['maxDimension'],
    2048,
  ).clamp(512, 4096);
  img.Image output = decoded;
  if (max(decoded.width, decoded.height) > maxDimension) {
    final scale = maxDimension / max(decoded.width, decoded.height);
    output = img.copyResize(
      decoded,
      width: max(1, (decoded.width * scale).round()),
      height: max(1, (decoded.height * scale).round()),
      interpolation: img.Interpolation.average,
    );
  }
  final quality = _oculumVttInt(input['quality'], 76).clamp(45, 92);
  final encoded = Uint8List.fromList(img.encodeJpg(output, quality: quality));
  final hash = _oculumVttStableBytesHash(
    encoded,
  ).toRadixString(16).padLeft(8, '0');
  return <String, dynamic>{
    'assetId': 'vtt_${encoded.length}_$hash',
    'bytes': encoded,
    'base64': base64Encode(encoded),
    'mime': 'image/jpeg',
    'width': output.width,
    'height': output.height,
  };
}
