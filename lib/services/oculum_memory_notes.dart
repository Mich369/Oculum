import 'package:flutter/material.dart' show StringCharacters;
import '../game/meccanio_rules.dart' show isMeccanioBookId;

/// A brief is an annotation, never a new receipt, journal entry or reward.
typedef EyeNote = ({
  String campaign,
  String tag,
  String id,
  String text,
  int revision,
});

const eyeNoteLength = 240;

bool validEyeTag(Object? tag) =>
    tag is String && tag.trim().isNotEmpty && tag != '---' && tag.trim() == tag;

bool validEyeText(Object? text) =>
    text is String &&
    text.trim().isNotEmpty &&
    text.length <= eyeNoteLength * 32 &&
    text.characters.length <= eyeNoteLength;

bool eyeDelegationConfirmed({
  required String? authenticatedRole,
  required String session,
  required String campaign,
  required List<Map<String, dynamic>> presence,
}) {
  if (authenticatedRole != 'coMaster' || session.isEmpty || campaign.isEmpty) {
    return false;
  }
  if (!presence.any(
    (user) => user['role'] == 'coMaster' && user['sessionId'] == session,
  )) {
    return false;
  }
  final masters = presence.where(
    (user) => user['role'] == 'master' && user['masterWriterCapable'] != false,
  );
  if (masters.length != 1 || masters.single['campaignId'] != campaign) {
    return false;
  }
  final editors = masters.single['memoryEditors'];
  return editors is List && editors.contains(session);
}

typedef EyeTarget = ({int index, String tag, bool editable});

/// An authenticated remote copy cannot assert ownership through its display
/// name or pet metadata. Only unambiguous local tag pairs link a pet to a PG.
List<EyeTarget> eyeTargets({
  required List<Map<String, dynamic>> sheets,
  required String activeTag,
  required bool manageCampaign,
  Set<String>? verifiedTags,
}) {
  final counts = <String, int>{};
  for (final sheet in sheets) {
    final tag = sheet['sheetTag'];
    if (tag is String && validEyeTag(tag)) {
      final key = tag.toUpperCase();
      counts[key] = (counts[key] ?? 0) + 1;
    }
  }
  bool flagged(dynamic value) =>
      value != null &&
      !const {'false', '0', 'no', ''}.contains('$value'.trim().toLowerCase());
  bool local(Map sheet) =>
      !flagged(sheet['realtimeSharedSheet']) &&
      (verifiedTags == null ||
          verifiedTags.contains('${sheet['sheetTag']}'.toUpperCase()));
  bool editable(Map sheet) =>
      local(sheet) &&
      !flagged(sheet['realtimeRestrictedByMaster']) &&
      !flagged(sheet['realtimeReadOnlyByMaster']);
  String? petOwner(Map sheet) {
    final mechanical =
        isMeccanioBookId('${sheet['monsterBookSourceId'] ?? ''}') ||
        sheet['alchemyPet'] == 'meccanio';
    if (!mechanical && sheet['alchemyPet'] == null) return null;
    final owner = mechanical
        ? sheet['meccanioOwnerTag']
        : sheet['alchemyPetOwnerTag'];
    return owner is String && owner.isNotEmpty ? owner : null;
  }

  Map<String, dynamic>? localSheet(String tag) {
    if (counts[tag.toUpperCase()] != 1) return null;
    return sheets.where((s) => s['sheetTag'] == tag && local(s)).firstOrNull;
  }

  var mayWrite = manageCampaign;
  if (!manageCampaign) {
    final active = localSheet(activeTag);
    if (active == null) return const [];
    // Opening the pet itself must respect the same owner restrictions as
    // opening it through its PG, including the server's accepted sheet tags.
    final ownerTag = petOwner(active);
    final owner = ownerTag == null ? active : localSheet(ownerTag);
    if (owner == null || ownerTag == activeTag) return const [];
    mayWrite = editable(active) && editable(owner);
  }
  final result = <EyeTarget>[];
  for (final (index, sheet) in sheets.indexed) {
    final tag = sheet['sheetTag'];
    if (tag is! String || counts[tag.toUpperCase()] != 1) continue;
    if (!manageCampaign &&
        tag != activeTag &&
        (!local(sheet) || petOwner(sheet) != activeTag)) {
      continue;
    }
    result.add((
      index: index,
      tag: tag,
      editable: manageCampaign || (mayWrite && editable(sheet)),
    ));
  }
  return result;
}

Iterable<EyeNote> readEyeNotes(Map sheet, String campaign) sync* {
  final raw = sheet['eyeMemoryNotes'];
  final tag = sheet['sheetTag'];
  if (raw is! List || campaign.isEmpty || !validEyeTag(tag)) return;
  for (final row in raw.whereType<Map>()) {
    if (row['campaign'] != campaign ||
        row['tag'] != tag ||
        !validEyeTag(row['id']) ||
        !validEyeText(row['text']) ||
        row['revision'] is! int ||
        row['revision'] < 1) {
      continue;
    }
    yield (
      campaign: campaign,
      tag: tag as String,
      id: row['id'] as String,
      text: row['text'] as String,
      revision: row['revision'] as int,
    );
  }
}

/// Compare the original with the current row on every commit. No index
/// captured before a dialog may be used for a later write.
bool saveEyeNote({
  required List<Map<String, dynamic>> sheets,
  required String activeTag,
  required bool manageCampaign,
  required String campaign,
  required EyeNote original,
  required String text,
}) {
  if (campaign.isEmpty ||
      original.campaign != campaign ||
      !validEyeTag(original.id) ||
      !validEyeText(text)) {
    return false;
  }
  final target = eyeTargets(
    sheets: sheets,
    activeTag: activeTag,
    manageCampaign: manageCampaign,
  ).where((t) => t.tag == original.tag && t.editable).firstOrNull;
  if (target == null) return false;
  final sheet = sheets[target.index];
  final raw = sheet['eyeMemoryNotes'] ?? const [];
  if (raw is! List) return false;
  final rows = List<dynamic>.of(raw);
  final existing = rows.whereType<Map>().where(
    (row) => row['id'] == original.id && row['campaign'] == campaign,
  );
  if (original.revision == 0) {
    if (existing.isNotEmpty) return false;
  } else if (existing.length != 1 ||
      !readEyeNotes(sheet, campaign).contains(original)) {
    return false;
  }
  final next = <String, dynamic>{
    if (existing.isNotEmpty) ...Map<String, dynamic>.from(existing.single),
    'campaign': campaign,
    'tag': original.tag,
    'id': original.id,
    'text': text.trim(),
    'revision': original.revision + 1,
  };
  if (existing.isEmpty) {
    rows.add(next);
  } else {
    rows[rows.indexOf(existing.single)] = next;
  }
  sheet['eyeMemoryNotes'] = rows;
  return true;
}
