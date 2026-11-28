import 'dart:async';

import 'package:flutter/material.dart';

import 'oculum_campaign_directory.dart';
import 'oculum_cloud_save_service.dart';

Future<Set<String>?> showOculumLocalCampaignLinkDialog({
  required BuildContext context,
  required bool english,
  required Map<String, String> campaigns,
}) {
  String t(String italian, String englishText) =>
      english ? englishText : italian;
  final selected = <String>{};
  return showDialog<Set<String>>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        scrollable: true,
        title: Text(
          t('Collega le tue campagne Master', 'Link your Master campaigns'),
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t(
                  'Seleziona le campagne che ti appartengono. Solo i nomi compariranno su «Altri dispositivi» per questo account. Il trasferimento delle schede e dei salvataggi avviene a parte.',
                  'Select the campaigns you own. Only their names will appear under “Other devices” for this account. Sheets and saves are transferred separately.',
                ),
              ),
              const SizedBox(height: 8),
              for (final entry in campaigns.entries)
                CheckboxListTile(
                  key: ValueKey(('campaign-link', entry.key)),
                  contentPadding: EdgeInsets.zero,
                  title: Text(entry.value),
                  value: selected.contains(entry.key),
                  onChanged: (checked) => setState(() {
                    if (checked == true) {
                      selected.add(entry.key);
                    } else {
                      selected.remove(entry.key);
                    }
                  }),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(t('Annulla', 'Cancel')),
          ),
          FilledButton(
            onPressed: selected.isEmpty
                ? null
                : () =>
                      Navigator.pop(dialog, Set<String>.unmodifiable(selected)),
            child: Text(t('Collega', 'Link')),
          ),
        ],
      ),
    ),
  );
}

Future<String?> showOculumCampaignRecoveryCopyDialog({
  required BuildContext context,
  required Listenable accountChanges,
  required bool Function() stillAuthorized,
  required Future<List<OculumCloudSaveSummary>> Function(int offset) load,
  required String campaignName,
  required bool english,
}) => showDialog<String>(
  context: context,
  builder: (_) => _OculumCampaignRecoveryCopyDialog(
    accountChanges: accountChanges,
    stillAuthorized: stillAuthorized,
    load: load,
    campaignName: campaignName,
    english: english,
  ),
);

class _OculumCampaignRecoveryCopyDialog extends StatefulWidget {
  const _OculumCampaignRecoveryCopyDialog({
    required this.accountChanges,
    required this.stillAuthorized,
    required this.load,
    required this.campaignName,
    required this.english,
  });

  final Listenable accountChanges;
  final bool Function() stillAuthorized;
  final Future<List<OculumCloudSaveSummary>> Function(int offset) load;
  final String campaignName;
  final bool english;

  @override
  State<_OculumCampaignRecoveryCopyDialog> createState() =>
      _OculumCampaignRecoveryCopyDialogState();
}

class _OculumCampaignRecoveryCopyDialogState
    extends State<_OculumCampaignRecoveryCopyDialog> {
  final _copies = <String, OculumCloudSaveSummary>{};
  int _nextOffset = 0;
  bool _more = true;
  bool _busy = false;
  bool _failed = false;
  bool _accountChanged = false;

  String _t(String italian, String english) =>
      widget.english ? english : italian;

  @override
  void initState() {
    super.initState();
    widget.accountChanges.addListener(_checkAccount);
    _accountChanged = !widget.stillAuthorized();
    unawaited(_load());
  }

  @override
  void dispose() {
    widget.accountChanges.removeListener(_checkAccount);
    super.dispose();
  }

  void _checkAccount() {
    if (_accountChanged || widget.stillAuthorized()) return;
    setState(() {
      _accountChanged = true;
      _copies.clear();
    });
  }

  Future<void> _load() async {
    if (_busy || !_more || _accountChanged || !widget.stillAuthorized()) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final page = await widget.load(_nextOffset);
      if (!mounted || _accountChanged || !widget.stillAuthorized()) return;
      setState(() {
        for (final copy in page) {
          _copies[copy.id] = copy;
        }
        _nextOffset += page.length;
        _more = page.length == OculumCloudSaveService.folderPageSize;
      });
    } catch (_) {
      if (mounted && !_accountChanged && widget.stillAuthorized()) {
        setState(() => _failed = true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(
        _t('Recupera una copia della campagna', 'Recover a campaign copy'),
      ),
      content: SizedBox(
        width: 440,
        child: _accountChanged
            ? Text(
                _t(
                  'L’account è cambiato. Riapri Campagne.',
                  'The account changed. Reopen Campaigns.',
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_copies.isNotEmpty)
                    Text(
                      _t(
                        'Scegli una copia di ${widget.campaignName}. Verrà aggiunta tra le campagne locali con un nuovo ID.',
                        'Choose a backup for ${widget.campaignName}. The copy will be added to local campaigns with a new ID.',
                      ),
                    ),
                  for (final copy in _copies.values)
                    ListTile(
                      key: ValueKey(copy.id),
                      title: Text(
                        dates.formatCompactDate(copy.updatedAt.toLocal()),
                      ),
                      subtitle: Text(
                        dates.formatTimeOfDay(
                          TimeOfDay.fromDateTime(copy.updatedAt.toLocal()),
                        ),
                      ),
                      trailing: const Icon(Icons.add),
                      onTap: () {
                        if (widget.stillAuthorized()) {
                          Navigator.pop(context, copy.id);
                        }
                      },
                    ),
                  if (_busy) const LinearProgressIndicator(),
                  if (!_busy && !_failed && _copies.isEmpty)
                    Text(
                      _t(
                        'Nessuna copia cloud per questo tipo di dispositivo.',
                        'There are no cloud backups for this type of device.',
                      ),
                    ),
                  if (_failed)
                    Text(
                      _t('Copie non disponibili.', 'Backups are unavailable.'),
                    ),
                  if (!_busy && _more)
                    TextButton(
                      onPressed: _load,
                      child: Text(
                        _failed
                            ? _t('Riprova', 'Retry')
                            : _t('Carica altre copie', 'Load more backups'),
                      ),
                    ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(_t('Chiudi', 'Close')),
        ),
      ],
    );
  }
}

/// Displays only server-authorized directory labels for the active account.
class OculumCampaignDirectoryPanel extends StatefulWidget {
  const OculumCampaignDirectoryPanel({
    super.key,
    required this.accountChanges,
    required this.currentAccountId,
    required this.load,
    required this.openOwn,
    required this.openShared,
    required this.english,
    required this.accent,
    this.publishOwn,
    this.linkLocal,
    this.activeCampaignId = '',
    this.activeShareRoomId,
    this.setSharing,
    this.renameMaster,
  });

  final Listenable accountChanges;
  final String? Function() currentAccountId;
  final Future<OculumCampaignDirectory> Function(String accountId) load;
  final Future<bool> Function(String accountId)? publishOwn;
  final Future<void> Function(String accountId)? linkLocal;
  final Future<void> Function(String accountId, OculumOtherDeviceCampaign item)
  openOwn;
  final Future<void> Function(String accountId, OculumSharedCampaign item)
  openShared;
  final bool english;
  final Color accent;
  final String activeCampaignId;
  final String? activeShareRoomId;
  final Future<void> Function(String accountId, bool share)? setSharing;
  final Future<void> Function(String accountId)? renameMaster;

  @override
  State<OculumCampaignDirectoryPanel> createState() =>
      _OculumCampaignDirectoryPanelState();
}

class _OculumCampaignDirectoryPanelState
    extends State<OculumCampaignDirectoryPanel>
    with WidgetsBindingObserver {
  String? _accountId;
  OculumCampaignDirectory? _directory;
  int _generation = 0;
  bool _busy = false;
  bool _failed = false;
  bool _publicationFailed = false;

  String _t(String italian, String english) =>
      widget.english ? english : italian;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.accountChanges.addListener(_accountChanged);
    _accountChanged();
  }

  @override
  void didUpdateWidget(OculumCampaignDirectoryPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.accountChanges != oldWidget.accountChanges) {
      oldWidget.accountChanges.removeListener(_accountChanged);
      widget.accountChanges.addListener(_accountChanged);
    }
    _accountChanged();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _accountId != null && !_busy) {
      unawaited(_reload());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.accountChanges.removeListener(_accountChanged);
    super.dispose();
  }

  bool _isCurrent(String id, int generation) =>
      mounted &&
      _accountId == id &&
      widget.currentAccountId() == id &&
      generation == _generation;

  void _accountChanged() {
    final account = widget.currentAccountId();
    if (_accountId == account) return;
    final generation = ++_generation;
    setState(() {
      _accountId = account;
      _directory = null;
      _busy = account != null;
      _failed = false;
      _publicationFailed = false;
    });
    if (account != null) unawaited(_request(account, generation));
  }

  Future<void> _reload() async {
    final account = _accountId;
    if (account == null || widget.currentAccountId() != account || _busy) {
      return;
    }
    final generation = ++_generation;
    setState(() {
      _directory = null;
      _busy = true;
      _failed = false;
      _publicationFailed = false;
    });
    await _request(account, generation);
  }

  Future<void> _request(String account, int generation) async {
    var publicationFailed = false;
    if (widget.publishOwn case final publish?) {
      try {
        publicationFailed = !await publish(account);
      } catch (_) {
        publicationFailed = true;
      }
      if (!_isCurrent(account, generation)) return;
    }
    try {
      final result = await widget.load(account);
      if (!_isCurrent(account, generation)) return;
      setState(() {
        _directory = result;
        _busy = false;
        _failed = false;
        _publicationFailed = publicationFailed;
      });
    } catch (_) {
      if (!_isCurrent(account, generation)) return;
      setState(() {
        _directory = null;
        _busy = false;
        _failed = true;
        _publicationFailed = publicationFailed;
      });
    }
  }

  void _notice(String message) => ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(message)));

  Future<void> _act(Future<void> Function(String, int) action) async {
    final account = _accountId;
    if (account == null || widget.currentAccountId() != account || _busy) {
      return;
    }
    final generation = ++_generation;
    setState(() => _busy = true);
    try {
      await action(account, generation);
    } catch (_) {
      if (!_isCurrent(account, generation)) return;
      setState(() {
        _directory = null;
        _failed = true;
      });
    } finally {
      if (_isCurrent(account, generation)) setState(() => _busy = false);
    }
  }

  Future<void> _openShared(OculumSharedCampaign previous) =>
      _act((account, generation) async {
        final current = await widget.load(account);
        if (!_isCurrent(account, generation)) return;
        setState(() => _directory = current);
        final item = current.shared.where((row) {
          return row.roomId == previous.roomId &&
              row.ownerId == previous.ownerId &&
              row.campaignId == previous.campaignId;
        }).firstOrNull;
        if (item == null) {
          _notice(
            _t(
              'La campagna non è più condivisa con te.',
              'This campaign is no longer shared with you.',
            ),
          );
          return;
        }
        await widget.openShared(account, item);
      });

  Future<void> _manage(Future<void> Function(String) action) => _act((
    account,
    generation,
  ) async {
    await action(account);
    if (_isCurrent(account, generation)) await _request(account, generation);
  });

  String _platform(String platform) => switch (platform) {
    'windows' => 'Windows',
    'macos' => 'macOS',
    'linux' => 'Linux',
    'android' => 'Android',
    'ios' => 'iOS',
    'web' => 'Web',
    _ => _t('Altro dispositivo', 'Other device'),
  };

  @override
  Widget build(BuildContext context) {
    final account = _accountId;
    if (account == null || widget.currentAccountId() != account) {
      return Text(
        _t(
          'Accedi per vedere campagne sugli altri dispositivi e condivise.',
          'Sign in to see campaigns on other devices and shared campaigns.',
        ),
      );
    }
    final directory = _directory;
    final groups = <String, List<OculumSharedCampaign>>{};
    for (final item in directory?.shared ?? const <OculumSharedCampaign>[]) {
      groups.putIfAbsent(item.ownerId, () => []).add(item);
    }
    final owners = groups.values.toList()
      ..sort(
        (a, b) => a.first.ownerName.toLowerCase().compareTo(
          b.first.ownerName.toLowerCase(),
        ),
      );
    final room = widget.activeShareRoomId;
    final sharing =
        room != null &&
        (directory?.ownedShares.any(
              (item) =>
                  item.roomId == room &&
                  item.campaignId == widget.activeCampaignId,
            ) ??
            false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _t('Campagne online', 'Online campaigns'),
                style: TextStyle(
                  color: widget.accent,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            IconButton(
              key: const ValueKey('campaign-directory-refresh'),
              tooltip: _t(
                'Aggiorna campagne online',
                'Refresh online campaigns',
              ),
              onPressed: _busy ? null : _reload,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        if (_busy) const LinearProgressIndicator(),
        if (_failed)
          Text(
            _t(
              'Elenco online non disponibile. Aggiorna per riprovare.',
              'Online list unavailable. Refresh to try again.',
            ),
          ),
        if (_publicationFailed)
          Text(
            _t(
              'I nomi delle campagne di questo dispositivo non sono stati sincronizzati. Aggiorna per riprovare.',
              'Campaign names from this device could not be synced. Refresh to try again.',
            ),
          ),
        if (widget.linkLocal case final link?)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : () => _manage(link),
              icon: const Icon(Icons.link),
              label: Text(
                _t(
                  'Collega campagne al tuo account',
                  'Link campaigns to your account',
                ),
              ),
            ),
          ),
        if (directory != null) ...[
          ExpansionTile(
            key: PageStorageKey('campaign-devices:$account'),
            leading: const Icon(Icons.devices_outlined),
            title: Text(_t('Altri dispositivi', 'Other devices')),
            children: [
              if (directory.otherDevices.isEmpty)
                ListTile(
                  title: Text(
                    _t(
                      'Nessuna campagna Master su altri dispositivi.',
                      'No Master campaigns on other devices.',
                    ),
                  ),
                  subtitle: Text(
                    _t(
                      'Sul dispositivo dove si trova la campagna, entra come Master e collegala al tuo account. Poi aggiorna qui con lo stesso account.',
                      'On the device with the campaign, enter as Master and link it to your account. Then refresh here using the same account.',
                    ),
                  ),
                ),
              for (final item in directory.otherDevices)
                ListTile(
                  key: ValueKey((item.deviceId, item.campaignId)),
                  title: Text(item.campaignName),
                  subtitle: Text(_platform(item.platform)),
                  trailing: const Icon(Icons.cloud_download_outlined),
                  onTap: _busy
                      ? null
                      : () => _act((id, _) => widget.openOwn(id, item)),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: 8,
              top: 8,
              bottom: 4,
            ),
            child: Text(
              _t('Condivise dai Master', 'Shared by Masters'),
              style: TextStyle(
                color: widget.accent,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (owners.isEmpty)
            ListTile(
              dense: true,
              title: Text(
                _t(
                  'Nessuna campagna condivisa con te.',
                  'No campaigns shared with you.',
                ),
              ),
            ),
          for (final campaigns in owners)
            ExpansionTile(
              key: PageStorageKey((
                'campaign-master',
                account,
                campaigns.first.ownerId,
              )),
              leading: const Icon(Icons.folder_outlined),
              title: Text(campaigns.first.ownerName),
              children: [
                for (final item in campaigns)
                  ListTile(
                    key: ValueKey((item.roomId, item.campaignId)),
                    title: Text(item.campaignName),
                    trailing: const Icon(Icons.arrow_forward),
                    onTap: _busy ? null : () => _openShared(item),
                  ),
              ],
            ),
          if (widget.renameMaster != null ||
              (room != null && widget.setSharing != null))
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (widget.renameMaster case final rename?)
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _manage(rename),
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(
                      _t('Nome Master visibile', 'Visible Master name'),
                    ),
                  ),
                if (room != null && widget.setSharing != null)
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () =>
                              _manage((id) => widget.setSharing!(id, !sharing)),
                    icon: Icon(
                      sharing ? Icons.link_off : Icons.folder_shared_outlined,
                    ),
                    label: Text(
                      sharing
                          ? _t('Revoca condivisione', 'Revoke sharing')
                          : _t(
                              'Condividi campagna della stanza',
                              'Share room campaign',
                            ),
                    ),
                  ),
              ],
            ),
        ],
      ],
    );
  }
}
