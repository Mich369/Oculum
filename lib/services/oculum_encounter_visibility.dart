/// Only explicitly discovered information leaves the Master's encounter.
/// Existing token identities and portraits are retained locally.
Map<String, dynamic> oculumPublicEncounterIdentity(Map<String, dynamic> token) {
  final type = '${token['type'] ?? ''}'.toLowerCase();
  final hiddenCreature =
      token['side'] == 'enemy' ||
      type.contains('mostro') ||
      type.contains('monster');
  final visibleName =
      [token['name'], token['visibleTitleName'], token['sheetTag'], token['id']]
          .map((value) => '${value ?? ''}'.trim())
          .firstWhere(
            (value) => value.isNotEmpty && value != '???',
            orElse: () => '???',
          );
  return {
    'name': hiddenCreature && token['nameRevealed'] != true
        ? '???'
        : visibleName,
    'imageBase64': '${token['imageBase64'] ?? ''}',
    // Generic monster art is never substituted for a Master's portrait.
    'spriteAssetPath': hiddenCreature
        ? ''
        : '${token['spriteAssetPath'] ?? ''}',
    'level': token['level'] ?? 0,
    if (token['blindSpotDiscovered'] == true)
      'discoveredBlindSpot': '${token['discoveredBlindSpot'] ?? ''}',
  };
}

/// Link only the restricted, already delivered public pawn preview to its
/// live registry entry. Weak keys drop stale/replaced records. Nothing is
/// appended to the record, an initiative snapshot or a saved character.
typedef _PublicPawnPortrait = ({
  String viewerSession,
  String masterSession,
  String masterUser,
  String campaign,
  String tag,
  String name,
  String image,
});

final _publicPawnPortraits = Expando<_PublicPawnPortrait>();

/// Called after audience, owner and freshness checks in the receiver.
/// Reject all other routes before even inspecting the token projection.
void oculumAcceptPublicPawnPortrait(
  Map<String, dynamic> entry,
  Map<String, dynamic> packet,
  String viewerSession,
) {
  _publicPawnPortraits[entry] = null;
  if (viewerSession.isEmpty ||
      packet['senderRole'] != 'master' ||
      packet['authenticatedRole'] != 'master' ||
      packet['fromMaster'] != true ||
      packet['masterParty'] != true ||
      packet['targetAudience'] != 'players_enemy_tokens') {
    return;
  }
  final master = packet['authenticatedUserId'];
  final session = packet['sessionId'];
  final campaign = packet['campaignId'];
  final tag = packet['sheetId'];
  if (master is! String ||
      master.trim().isEmpty ||
      session is! String ||
      session.trim().isEmpty ||
      campaign is! String ||
      campaign.trim().isEmpty ||
      tag is! String ||
      tag.trim().isEmpty ||
      packet['ownerTag'] != tag) {
    return;
  }
  final preview = packet['sheet'];
  if (preview is! Map ||
      preview['sheetTag'] != tag ||
      preview['id'] != tag ||
      preview['realtimeRestrictedByMaster'] != true ||
      preview['inMasterParty'] != true ||
      preview['forgottenByBalena'] == true) {
    return;
  }
  final name = preview['nome'];
  final image = preview['immaginePersonaggioBase64'];
  if (name is! String ||
      name.trim().isEmpty ||
      name.trim() == '???' ||
      image is! String ||
      image.length <= 4096 ||
      image.length > 12 * 1024 * 1024) {
    return;
  }
  _publicPawnPortraits[entry] = (
    viewerSession: viewerSession,
    masterSession: session,
    masterUser: master,
    campaign: campaign,
    tag: tag,
    name: name,
    image: image,
  );
}

/// Only a real, visible public identity can reuse a previously received
/// preview. Never infer the picture from a tag alone or from personal memory.
String oculumPublicPawnPortrait(
  Map<String, dynamic> entry,
  Map<String, dynamic> token, {
  required String viewerSession,
  required String masterSession,
  required String masterUser,
  required String campaign,
}) {
  final preview = _publicPawnPortraits[entry];
  if (preview == null ||
      preview.viewerSession != viewerSession ||
      preview.masterSession != masterSession ||
      preview.masterUser != masterUser ||
      preview.campaign != campaign ||
      preview.tag != token['id'] ||
      (token['sheetTag'] != null && token['sheetTag'] != preview.tag) ||
      token['name'] != preview.name ||
      token['hidden'] == true ||
      token['visible'] == false ||
      token['outsideFight'] == true ||
      token['forgottenByBalena'] == true ||
      token['temporaryTurn'] == true ||
      token['duplicateAction'] == true ||
      token['healthLabel'] == '???' ||
      token['monsterBookId'] == 'il_doppione' ||
      const {'fled', 'expired'}.contains(token['status']) ||
      token['imageBase64'] != '') {
    return '';
  }
  return preview.image;
}
