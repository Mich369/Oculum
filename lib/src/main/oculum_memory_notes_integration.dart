part of '../../main.dart';

// Delegations are scoped to this Master connection, campaign and the approved
// co-Master session. They never become a permission on an exported sheet.
final _eyeEditors = Expando<Map<String, Set<String>>>();

extension _OculumMemoryNotes on _OculumHomePageState {
  bool get _eyeMaster {
    if (realtimeService?.isConnected == true || realtimeAutoReconnectEnabled) {
      return realtimeAuthenticatedMaster && realtimeIsMasterRole;
    }
    return !sonoCoMaster &&
        !isConnectedToMaster &&
        (isMasterHost || (modalitaMaster && !relayConnected));
  }

  bool get _eyeManage {
    if (_eyeMaster) return true;
    final service = realtimeService;
    return service != null &&
        service.isConnected &&
        eyeDelegationConfirmed(
          authenticatedRole: service.authenticatedRole,
          session: service.roomSessionId,
          campaign: permissionCampaignId,
          presence: realtimeUsers,
        );
  }

  Set<String> get _currentEyeEditors {
    final service = realtimeService;
    if (service == null ||
        !realtimeAuthenticatedMaster ||
        !realtimeIsMasterRole ||
        activeCampaignId.isEmpty) {
      return const {};
    }
    final campaigns = _eyeEditors[service] ??= {};
    final editors = campaigns[activeCampaignId] ??= {};
    editors.retainAll(
      realtimeUsers
          .where((row) => row['role'] == 'coMaster')
          .map((row) => row['sessionId'])
          .whereType<String>(),
    );
    return editors;
  }

  Iterable<Widget> _memoryDelegationOptions() sync* {
    final service = realtimeService;
    if (service == null ||
        !realtimeAuthenticatedMaster ||
        !realtimeIsMasterRole ||
        activeCampaignId.isEmpty) {
      return;
    }
    final campaign = activeCampaignId;
    for (final user in realtimeUsers) {
      final id = user['sessionId'];
      if (user['role'] != 'coMaster' || id is! String || id.isEmpty) continue;
      final name = user['playerName'] ?? 'Co-Master';
      yield SwitchListTile(
        title: Text('${t('Occhi dei Ricordi', 'Eyes of Memory')} · $name'),
        subtitle: Text(
          t(
            'Gestisci i ricordi della campagna per questa sessione.',
            'Manage campaign memories for this session.',
          ),
        ),
        value: _currentEyeEditors.contains(id),
        onChanged: (enabled) {
          if (!mounted ||
              service != realtimeService ||
              !realtimeAuthenticatedMaster ||
              !realtimeIsMasterRole ||
              campaign != activeCampaignId ||
              !realtimeUsers.any(
                (row) => row['sessionId'] == id && row['role'] == 'coMaster',
              )) {
            return;
          }
          // ignore: invalid_use_of_protected_member
          setState(() {
            if (enabled) {
              _currentEyeEditors.add(id);
            } else {
              _currentEyeEditors.remove(id);
            }
          });
          unawaited(service.refreshPresence());
        },
      );
    }
  }

  List<EyeTarget> _eyeTargets(String tag, {required bool manage}) {
    final service = realtimeService;
    if (!manage &&
        service != null &&
        (service.isConnected || realtimeAutoReconnectEnabled)) {
      final own = realtimeUsers
          .where(
            (row) =>
                row['sessionId'] == service.roomSessionId &&
                row['userId'] == service.authenticatedUserId,
          )
          .firstOrNull;
      final tags = own?['localSheetTags'];
      if (!service.isConnected ||
          tags is! List ||
          !tags.contains(normalizeOculumFriendTag(tag).toUpperCase())) {
        return const [];
      }
      return eyeTargets(
        sheets: schedePersonaggio,
        activeTag: tag,
        manageCampaign: false,
        verifiedTags: tags.whereType<String>().toSet(),
      );
    }
    return eyeTargets(
      sheets: schedePersonaggio,
      activeTag: tag,
      manageCampaign: manage,
    );
  }

  void _openMemoryNotes(DiaryMemory memory, bool Function() current) {
    if (!current()) return;
    final campaign = activeCampaignId;
    final tag = sheetTagAt(schedaCorrente);
    final manage = _eyeManage;
    bool valid() => current() && manage == _eyeManage && campaign.isNotEmpty;
    final sources = <(String, String), DiaryDocument>{};
    for (final relation in memory.relations) {
      final doc = relation.evidence.document;
      if (doc.isRecorded && validEyeTag(doc.ownerTag)) {
        sources[(doc.ownerTag, doc.id)] = doc;
      }
    }
    EyeBook? readBook() {
      if (!valid()) return null;
      final targets = _eyeTargets(tag, manage: manage);
      final owners = <String, String>{};
      final notes = <EyeNote>[];
      for (final target in targets) {
        final name = nomeSchedaPersonaggio(target.index);
        owners[target.tag] = targets.length > 1
            ? '$name · ${target.tag}'
            : name;
        notes.addAll(readEyeNotes(schedePersonaggio[target.index], campaign));
      }
      final receipts =
          sources.values
              .where((doc) => owners.containsKey(doc.ownerTag))
              .toList()
            ..sort((a, b) => b.compareDay(a));
      return (
        owners: owners,
        writable: {
          for (final target in targets)
            if (target.editable) target.tag,
        },
        notes: notes,
        receipts: receipts,
      );
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OculumMemoryNotesPage(
          campaign: campaign,
          english: linguaInglese,
          changes: diaryKnowledgeRevision,
          readBook: readBook,
          save: (original, text) async {
            if (!valid() ||
                !datiCaricati ||
                salvataggioBloccatoPerErrore ||
                !_eyeTargets(tag, manage: manage).any(
                  (target) => target.editable && target.tag == original.tag,
                ) ||
                (!original.id.startsWith('note:') &&
                    !sources.containsKey((original.tag, original.id)))) {
              return false;
            }
            if (!saveEyeNote(
              sheets: schedePersonaggio,
              activeTag: tag,
              manageCampaign: manage,
              campaign: campaign,
              original: original,
              text: text,
            )) {
              return false;
            }
            salvataggioMutazioneRevisione++;
            diaryKnowledgeRevision.value++;
            await forzaSalvataggioImmediato(soloLocale: true);
            return true;
          },
        ),
      ),
    );
  }
}
