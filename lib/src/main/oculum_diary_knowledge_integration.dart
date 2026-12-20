part of '../../main.dart';

extension _OculumDiaryKnowledgeIntegration on _OculumHomePageState {
  String diaryKnowledgeRoom() {
    if (realtimeService != null) return realtimeService!.normalizedRoomId;
    final room = realtimeRoomController.text.trim().replaceAll(
      RegExp(r'[^A-Za-z0-9_-]'),
      '_',
    );
    return room.isEmpty ? 'test' : room.substring(0, min(64, room.length));
  }

  String diaryKnowledgeSenderTag() =>
      ownedOculumTags().firstOrNull?.toUpperCase() ?? '';

  List<Map<String, String>> diaryKnowledgeRecipients() {
    final own = {
      for (final sheet in schedePersonaggio)
        if (!readBoolValue(sheet['realtimeSharedSheet']))
          normalizeOculumFriendTag('${sheet['sheetTag'] ?? ''}').toUpperCase(),
    };
    final recipients = <String, String>{};
    for (final sheet in schedePersonaggio) {
      if (sheet['realtimeSharedSheet'] != true) continue;
      final tag =
          '${sheet['realtimeOwnerTag'] ?? sheet['realtimeSourceSheetTag'] ?? ''}'
              .trim();
      if (tag.isNotEmpty &&
          !own.contains(tag.toUpperCase()) &&
          !isOculumFriendBlocked(tag)) {
        recipients[tag.toUpperCase()] =
            '${sheet['realtimeOwnerName'] ?? sheet['nome'] ?? tag}';
      }
    }
    for (final user in realtimeUsers) {
      if (user['role'] == 'master') continue;
      final tag = '${user['activeSheetTag'] ?? ''}'.trim();
      if (tag.isNotEmpty &&
          !own.contains(tag.toUpperCase()) &&
          !isOculumFriendBlocked(tag)) {
        recipients[tag.toUpperCase()] = '${user['playerName'] ?? tag}';
      }
    }
    return [
      for (final entry in recipients.entries)
        {'tag': entry.key, 'name': entry.value},
    ];
  }

  Future<void> chooseDiaryKnowledgeRecipients(DiaryEntity entity) async {
    if (!_eyeMaster) return;
    final sender = diaryKnowledgeSenderTag();
    if (sender.isEmpty) return;
    final scope = permissionScope;
    final ledger = diaryRoleLedger;
    final service = realtimeService;
    final targets = _contentRecipients(
      () => {
        for (final member in diaryKnowledgeRecipients())
          member['tag']!: (
            index: -1,
            title: member['name']!,
            subtitle: member['tag']!,
          ),
      },
      allowed: () => _eyeMaster && identical(ledger, diaryRoleLedger),
    );
    var includeRole = true, includeName = false;
    final approved = await oculumShowDialogUntilClosed<bool>(
      context: context,
      builder: (context) => _RecipientDialog(
        recipients: targets,
        builder: (context, refresh) => AlertDialog(
          title: Text('Condividi ${entity.name}'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Le correzioni restano private finché scegli di condividerle. I destinatari ricevono solo i campi selezionati.',
                  ),
                  CheckboxListTile(
                    value: includeRole,
                    onChanged: (value) =>
                        refresh(() => includeRole = value ?? false),
                    title: Text(
                      'Ruolo: ${diaryEditableRoles[entity.kind] ?? entity.kind}',
                    ),
                  ),
                  CheckboxListTile(
                    value: includeName,
                    onChanged: (value) =>
                        refresh(() => includeName = value ?? false),
                    title: Text('Nome: ${entity.name}'),
                  ),
                  _sheetTargetSelector(
                    targets,
                    refresh,
                    heading: 'Destinatari',
                    emptyMessage:
                        'Nessun membro con un tag disponibile. Le correzioni locali funzionano comunque.',
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Mantieni solo per me'),
            ),
            FilledButton(
              key: const ValueKey('content-send'),
              onPressed:
                  targets.selected.isEmpty || (!includeRole && !includeName)
                  ? null
                  : () {
                      if (targets.confirm(context, refresh)) {
                        Navigator.pop(context, true);
                      }
                    },
              child: const Text('Condividi'),
            ),
          ],
        ),
      ),
    );
    if (!mounted ||
        approved != true ||
        !targets.verify() ||
        sender != diaryKnowledgeSenderTag() ||
        !_eyeMaster ||
        scope != permissionScope ||
        !identical(service, realtimeService) ||
        !identical(ledger, diaryRoleLedger)) {
      return;
    }
    diaryKnowledgeSync.enqueue(
      room: diaryKnowledgeRoom(),
      senderTag: sender,
      recipients: targets.selected,
      entity: entity,
      originalName: diaryRoleLedger.originalNameOf(entity),
      role: includeRole ? entity.kind : null,
      displayName: includeName ? entity.name : null,
    );
    await forzaSalvataggioImmediato(soloLocale: true);
    await flushDiaryKnowledge();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Condivisione registrata. Le consegne non confermate restano salvate per la sincronizzazione.',
        ),
      ),
    );
  }

  Future<void> flushDiaryKnowledge() async {
    if (!mounted || diaryKnowledgeSending) return;
    if (diaryKnowledgeSync.outbox.isEmpty) {
      diaryKnowledgeRetryTimer?.cancel();
      diaryKnowledgeRetryTimer = null;
      return;
    }
    diaryKnowledgeRetryTimer ??= Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(flushDiaryKnowledge()),
    );
    final service = realtimeService;
    if (service?.isConnected != true || !realtimeIsMasterRole) return;
    diaryKnowledgeSending = true;
    try {
      for (final command in [...diaryKnowledgeSync.outbox]) {
        if (!mounted ||
            realtimeService != service ||
            !service!.isConnected ||
            !_eyeMaster) {
          break;
        }
        if (command['room'] != service.normalizedRoomId) continue;
        final key = diaryVerifiedKey(
          realtimeUsers,
          '${command['recipientTag']}',
        );
        if (key == null) continue;
        try {
          await service.sendDiaryKnowledge(
            diaryKnowledgeSync.seal(command, key),
          );
        } catch (_) {
          /* Durable queue is retried after reconnect. */
        }
      }
    } finally {
      diaryKnowledgeSending = false;
    }
  }

  Future<void> receiveDiaryKnowledge(
    String event,
    Map<String, dynamic> envelope,
  ) async {
    final service = realtimeService;
    if (!mounted ||
        service == null ||
        !service.isConnected ||
        envelope['room'] != diaryKnowledgeRoom()) {
      return;
    }
    final recipient = '${envelope['recipientTag']}';
    final own = ownedOculumTags().map((tag) => tag.toUpperCase()).toSet();
    if (!own.contains(recipient.toUpperCase())) return;
    final userId = envelope['authenticatedUserId'];
    final sessionId = envelope['sessionId'];
    if (userId is! String ||
        userId.isEmpty ||
        sessionId is! String ||
        sessionId.isEmpty) {
      return;
    }
    final key = diaryVerifiedKey(
      realtimeUsers,
      '${envelope['senderTag']}',
      masterOnly: event == 'diary_knowledge',
      userId: userId,
      sessionId: sessionId,
    );
    if (key == null) return;
    final command = diaryKnowledgeSync.open(envelope, key);
    if (command == null) return;
    if (event == 'diary_knowledge_ack') {
      if (command['kind'] != 'ack') return;
      if (diaryKnowledgeSync.acknowledge(
        '${command['id']}',
        '${command['senderTag']}',
      )) {
        await forzaSalvataggioImmediato(soloLocale: true);
      }
      return;
    }
    final accepted = diaryKnowledgeSync.accept(command);
    if (!accepted &&
        !diaryKnowledgeSync.received.any(
          (item) => item['id'] == command['id'],
        )) {
      return;
    }
    await forzaSalvataggioImmediato(soloLocale: true);
    if (!mounted ||
        service != realtimeService ||
        !service.isConnected ||
        envelope['room'] != diaryKnowledgeRoom()) {
      return;
    }
    if (openedEyeMemory != null) {
      final additions = DiaryMemoryBuilder().build(
        diaryKnowledgeSync.documentsFor(
          diaryKnowledgeRoom(),
          sheetTagAt(schedaCorrente),
        ),
        openedEyeMemory!.entities.values.toList(),
      );
      for (final entry in additions.entities.entries) {
        openedEyeMemory!.entities.putIfAbsent(entry.key, () => entry.value);
      }
      final sourceIds = openedEyeMemory!.relations
          .map((relation) => relation.evidence.document.id)
          .toSet();
      openedEyeMemory!.relations.addAll(
        additions.relations.where(
          (relation) => !sourceIds.contains(relation.evidence.document.id),
        ),
      );
      diaryRoleLedger.apply(openedEyeMemory!);
      diaryKnowledgeSync.apply(
        openedEyeMemory!,
        room: diaryKnowledgeRoom(),
        recipientTag: sheetTagAt(schedaCorrente),
        personal: diaryRoleLedger,
      );
      diaryKnowledgeRevision.value++;
    }
    final ack = {
      'id': command['id'],
      'kind': 'ack',
      'room': command['room'],
      'senderTag': recipient.toUpperCase(),
      'recipientTag': command['senderTag'],
    };
    await service.sendDiaryKnowledge(
      diaryKnowledgeSync.seal(ack, key),
      acknowledgement: true,
    );
  }
}
