part of 'stage.dart';

/// Current recipients of one declared action. Only already-visible actors
/// and their current receipts enter this view. A repeated shot on the same
/// recipient stays a separate row. Retransmission of an ID does not.
class _TargetGroup {
  _TargetGroup(this.items);
  final List<FightBeat> items;
  late final Map<String, FightBeat> recipients = {
    for (final item in items) item.to: item,
  };

  static _TargetGroup? read(
    FightBeat? focus,
    List<FightBeat> events,
    Map<String, Fighter> visible,
  ) {
    if (focus == null ||
        focus.groupId.isEmpty ||
        !visible.containsKey(focus.from)) {
      return null;
    }
    final found = <String, FightBeat>{};
    for (final event in events) {
      if (!focus.sharesCast(event) || !visible.containsKey(event.to)) continue;
      if (found[event.id]?.pending == false && event.pending) continue;
      found[event.id] = event;
    }
    if (!found.containsKey(focus.id) || found.length < 2) return null;
    return _TargetGroup(found.values.toList(growable: false));
  }

  String get title {
    final n = recipients.length;
    return n == 1 ? '${items.length} colpi' : '$n bersagli';
  }

  int get waiting => items.where((b) => b.pending).length;

  /// Do not label the last target's roll as a common attack die.
  bool get commonRoll => items.every(
    (b) => b.attack == items.first.attack && b.natural == items.first.natural,
  );

  Offset? focus(Map<String, Offset> positions) {
    final source = positions[items.first.from]!;
    Offset sum = Offset.zero;
    int count = 0;
    for (final id in recipients.keys) {
      final delta = positions[id]! - source;
      if (delta.distance < 1) continue;
      count++;
      sum += delta / delta.distance;
    }
    if (count < 2 || sum.distance < count * .32) return null;
    return sum / sum.distance;
  }
}

class _OutcomeMark extends StatelessWidget {
  const _OutcomeMark(this.beat, this.radius, this.shot);
  final FightBeat beat;
  final double radius;
  final _Shot? shot;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: shot?.clock ?? kAlwaysCompleteAnimation,
        builder: (context, _) {
          final elapsed = (shot?.ms ?? beat.length.toDouble()) - beat.impact;
          if (!beat.pending && elapsed < 0) return const SizedBox.shrink();
          final layer = elapsed ~/ 440;
          final ward = layer >= 0 && layer < beat.wards.length
              ? beat.wards[layer]
              : null;
          final (text, color) = switch (beat.contact) {
            Contact.pending => ('Difesa…', gold),
            _ when ward != null => (
              '${ward.purple ? "SO" : "S"} −${ward.amount}${ward.broken && elapsed - layer * 440 >= 218 ? " !" : ""}',
              ward.purple ? purple : cyan,
            ),
            _ when beat.hp > 0 => ('−${beat.hp} PV', coral),
            _ when beat.temp > 0 => ('−${beat.temp} temp.', gold),
            _ when beat.healed > 0 => ('+${beat.healed} PV', healingGreen),
            _ when beat.wards.isNotEmpty => (
              beat.wards.any((e) => e.broken)
                  ? 'Rotto · 0 PV persi'
                  : 'PV intatti',
              beat.wards.last.purple ? purple : cyan,
            ),
            Contact.dodge => ('Riflessi', mint),
            Contact.parry => ('Parata', cyan),
            _ => (beat.contact.title, ivory),
          };
          return Center(
            child: Container(
              key: ValueKey(('outcome', beat.to)),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: alpha(_night, .97),
                border: Border.all(color: color),
                borderRadius: BorderRadius.circular(4),
              ),
              child: _text(text, (radius * .31).clamp(11, 17), color),
            ),
          );
        },
      ),
    );
  }
}

class _GroupButton extends StatelessWidget {
  const _GroupButton(this.group, this.actor, this.open, this.phone);
  final _TargetGroup group;
  final Fighter actor;
  final VoidCallback open;
  final bool phone;
  @override
  Widget build(BuildContext context) {
    final event = group.items.first;
    final waiting = group.waiting;
    final subtitle = waiting == 0
        ? 'Vedi tutti gli esiti'
        : '$waiting in attesa';
    return Semantics(
      key: const ValueKey('eiva_result'),
      liveRegion: true,
      button: true,
      child: InkWell(
        key: const ValueKey('eiva_group'),
        onTap: open,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: _text(
                      '${actor.name.toUpperCase()}   /   ${group.title.toUpperCase()}',
                      phone ? 14 : 16,
                      actor.color,
                      false,
                      1.1,
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: _text(
                      event.title,
                      phone ? 22 : 28,
                      event.kind == Strike.heal ? healingGreen : ivory,
                      true,
                    ),
                  ),
                  Expanded(
                    flex: phone ? 3 : 2,
                    child: _text(subtitle, phone ? 14 : 16, gold),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: gold, size: 20),
          ],
        ),
      ),
    );
  }
}

/// Painted in the stage, not a second route holding an old copy of the
/// roster. Changes to visibility, effects and identity take effect at once.
class _GroupPanel extends StatelessWidget {
  const _GroupPanel(this.group, this.actors, this.close);
  final _TargetGroup group;
  final Map<String, Fighter> actors;
  final VoidCallback close;
  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ModalBarrier(
          color: const Color(0xbb000a0d),
          onDismiss: close,
          semanticsLabel: 'Chiudi esiti',
        ),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 510, maxHeight: 540),
              child: Material(
                key: const ValueKey('eiva_group_panel'),
                color: _night,
                shape: RoundedRectangleBorder(
                  side: const BorderSide(color: gold),
                  borderRadius: BorderRadius.circular(12),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(
                        left: 16,
                        top: 6,
                        bottom: 6,
                        right: 4,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _text(group.items.first.title, 22, ivory, true),
                                _text(
                                  '${actors[group.items.first.from]!.name}  ·  ${group.title}',
                                  14,
                                  gold,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: close,
                            tooltip: 'Chiudi esiti',
                            icon: const Icon(Icons.close, color: ivory),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: Color(0x444ec7ca)),
                    Flexible(
                      child: ListView.separated(
                        key: const ValueKey('eiva_group_receipts'),
                        shrinkWrap: true,
                        itemCount: group.items.length,
                        separatorBuilder: (_, _) =>
                            const Divider(height: 1, color: Color(0x444ec7ca)),
                        itemBuilder: (context, index) {
                          final b = group.items[index], a = actors[b.to]!;
                          final roll = [
                            if (b.attack != null)
                              'Attacco ${b.attack}${b.natural == null ? "" : " (d20 · ${b.natural})"}',
                            if (b.defense != null)
                              'Difesa ${b.defense}${b.defenseRoll == null ? "" : " (d20 · ${b.defenseRoll})"}',
                          ].join('   ·   ');
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 11,
                              horizontal: 16,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  a.name,
                                  style: TextStyle(
                                    color: a.color,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 17,
                                  ),
                                ),
                                if (roll.isNotEmpty)
                                  Text(
                                    roll,
                                    style: const TextStyle(
                                      color: _pale,
                                      fontSize: 13,
                                    ),
                                  ),
                                Text(
                                  b.contact == Contact.dodge
                                      ? 'Riflessi · ${b.result}'
                                      : b.result,
                                  style: TextStyle(
                                    color: b.healed > 0
                                        ? healingGreen
                                        : b.hp > 0
                                        ? coral
                                        : ivory,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
