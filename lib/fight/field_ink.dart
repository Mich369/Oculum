import 'package:flutter/material.dart';

/// Two opaque pigments. Strength controls the wash on the stage, never the
/// legibility of the markers or the game's shield and healing signals.
enum InkFlow {
  diagonal(Alignment.topLeft, Alignment.bottomRight, 'Diagonale'),
  horizontal(Alignment.centerLeft, Alignment.centerRight, 'Orizzontale'),
  vertical(Alignment.topCenter, Alignment.bottomCenter, 'Verticale'),
  radial(Alignment.center, Alignment.bottomRight, 'Radiale');

  const InkFlow(this.start, this.end, this.title);
  final Alignment start, end;
  final String title;
}

@immutable
class InkRamp {
  const InkRamp(
    this.first,
    this.last, {
    this.flow = InkFlow.diagonal,
    this.strength = .62,
  });
  final Color first, last;
  final InkFlow flow;
  final double strength;
  InkRamp withChange({
    Color? first,
    Color? last,
    InkFlow? flow,
    double? strength,
  }) => InkRamp(
    first ?? this.first,
    last ?? this.last,
    flow: flow ?? this.flow,
    strength: strength ?? this.strength,
  );
  InkRamp get reversed => withChange(first: last, last: first);

  /// Dark inks remain as chosen in the ornament and the wash. Their caption
  /// has its own contrast floor against the dark banner.
  Color get caption {
    if (first.computeLuminance() >= .255) return first;
    return Color.lerp(first, const Color(0xfff5f6ed), .61)!;
  }

  Gradient gradient({double opacity = 1, bool edge = false}) {
    final colors = [
      first.withValues(alpha: opacity),
      last.withValues(alpha: opacity),
    ];
    if (flow == InkFlow.radial && !edge) {
      return RadialGradient(colors: colors, radius: .76);
    }
    return LinearGradient(
      begin: flow == InkFlow.radial ? Alignment.topLeft : flow.start,
      end: flow.end,
      colors: colors,
    );
  }

  List<Object> encode() => [
    first.toARGB32(),
    last.toARGB32(),
    flow.index,
    (strength * 100).round(),
  ];
  static InkRamp? read(Object? data) {
    if (data is! List || data.length != 4 || data.any((v) => v is! int)) {
      return null;
    }
    final a = data[0] as int, b = data[1] as int;
    final flow = data[2] as int, strength = data[3] as int;
    if (a < 0 ||
        b < 0 ||
        a > 0xffffffff ||
        b > 0xffffffff ||
        flow < 0 ||
        flow >= InkFlow.values.length ||
        strength < 0 ||
        strength > 100) {
      return null;
    }
    return InkRamp(
      Color(a).withAlpha(255),
      Color(b).withAlpha(255),
      flow: InkFlow.values[flow],
      strength: strength / 100,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is InkRamp &&
      first == other.first &&
      last == other.last &&
      flow == other.flow &&
      strength == other.strength;
  @override
  int get hashCode => Object.hash(first, last, flow, strength);
}

/// Local preferences per viewpoint. Missing entries follow the Master
/// immediately, including late team changes or a reassigned participant.
@immutable
class FieldInk {
  const FieldInk({this.base, this.source, this.teams = const {}});
  final InkRamp? base;
  final String? source;
  final Map<String, InkRamp> teams;
  bool get empty => base == null && source == null && teams.isEmpty;

  FieldInk field(InkRamp? paint, String? mode) =>
      FieldInk(base: paint, source: mode, teams: teams);

  /// Share the same transition between the quick panel and the editor.
  /// A fully opaque solid swatch must not mask a newly selected photograph.
  FieldInk switchSource(
    String next, {
    required String fallback,
    double? remembered,
  }) {
    final previous = source ?? fallback;
    final ramp = base;
    if (ramp == null || previous == next) return field(ramp, next);
    final strength =
        remembered ??
        (next == 'colour'
            ? 1.0
            : previous == 'colour' || ramp.strength >= 1
            ? .40
            : ramp.strength);
    return field(ramp.withChange(strength: strength), next);
  }

  FieldInk team(String id, InkRamp? paint) {
    final updated = {...teams}..remove(id);
    if (paint != null) updated[id] = paint;
    return FieldInk(
      base: base,
      source: source,
      teams: Map.unmodifiable(updated),
    );
  }

  // Bounded on both read and write. The presentation layer supplies opaque
  // keys. No request, team label, portrait or character is serialized.
  Map<String, Object> encode() => {
    if (base != null) 'base': base!.encode(),
    'source': ?source,
    if (teams.isNotEmpty)
      'teams': {
        for (final e in teams.entries.skip(
          teams.length > 48 ? teams.length - 48 : 0,
        ))
          if (e.key.isNotEmpty && e.key.length <= 96) e.key: e.value.encode(),
      },
  };

  static FieldInk read(Object? raw) {
    if (raw is! Map) return const FieldInk();
    final sides = raw['teams'];
    final style = <String, InkRamp>{};
    if (sides is Map) {
      for (final e in sides.entries.take(48)) {
        final k = e.key;
        if (k is! String || k.isEmpty || k.length > 96) continue;
        final ramp = InkRamp.read(e.value);
        if (ramp != null) style[k] = ramp;
      }
    }
    final mode = raw['source'];
    return FieldInk(
      source: const {'master', 'monster', 'colour'}.contains(mode)
          ? mode as String
          : null,
      base: InkRamp.read(raw['base']),
      teams: Map.unmodifiable(style),
    );
  }
}
