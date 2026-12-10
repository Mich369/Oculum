part of 'oculum_lite_run.dart';

enum LiteDamageElement {
  roccia('Roccia'),
  ghiaccio('Ghiaccio'),
  fango('Fango'),
  fulmine('Fulmine');

  const LiteDamageElement(this.label);
  final String label;
}

enum LiteSunkenCrabMove {
  saxypinch('Saxypinch', LiteEnemyKind.sacrycrab, LiteDamageElement.roccia),
  lapyguard('Lapyguard', LiteEnemyKind.sacrycrab, null),
  gelypinch('Gelypinch', LiteEnemyKind.gelycryn, LiteDamageElement.ghiaccio),
  glacygrip('Glacygrip', LiteEnemyKind.gelycryn, LiteDamageElement.ghiaccio);

  const LiteSunkenCrabMove(this.label, this.species, this.element);
  final String label;
  final LiteEnemyKind species;
  final LiteDamageElement? element;

  bool get critical => this == glacygrip;
}

extension LiteSunkenCrabCombat on LiteEnemy {
  double get lapyguardShield => _lapyguardShield;
  double get lapyguardCapacity => maxHp * .18;

  LiteSunkenCrabMove? get sunkenCrabMove =>
      attacking ? _sunkenCrabMove ?? _ordinaryCrabMove : null;

  LiteSunkenCrabMove? get _ordinaryCrabMove => switch (kind) {
    LiteEnemyKind.sacrycrab => LiteSunkenCrabMove.saxypinch,
    LiteEnemyKind.gelycryn => LiteSunkenCrabMove.gelypinch,
    _ => null,
  };

  LiteSunkenCrabMove? _finishCrabMove() {
    final move = _sunkenCrabMove ?? _ordinaryCrabMove;
    _sunkenCrabMove = null;
    return move;
  }

  void _restoreSunkenCrab(Object? savedMove, Object? savedShield) {
    _sunkenCrabMove = LiteSunkenCrabMove.values
        .where((move) => move.species == kind && move.name == savedMove)
        .firstOrNull;
    if (kind == LiteEnemyKind.sacrycrab) {
      final shield = _num(savedShield);
      if (shield.isFinite) {
        _lapyguardShield = shield.clamp(0.0, lapyguardCapacity);
      }
    }
  }

  void _prepareSacrycrabMove() {
    final shelter =
        combatCycle.isOdd && hp <= maxHp * .70 && _lapyguardShield <= 0;
    _sunkenCrabMove = shelter
        ? LiteSunkenCrabMove.lapyguard
        : LiteSunkenCrabMove.saxypinch;
    if (shelter) windup = .55;
  }

  double _absorbLapyguard(double damage) {
    final absorbed = min(_lapyguardShield, damage);
    _lapyguardShield -= absorbed;
    return absorbed;
  }
}
