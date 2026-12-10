import 'package:flutter/material.dart';

import '../game/oculum_lite_coop.dart';
import '../game/oculum_lite_run.dart';

class OculumLiteTradeDialog extends StatefulWidget {
  const OculumLiteTradeDialog({super.key, required this.session});
  final OculumLiteCoop session;

  @override
  State<OculumLiteTradeDialog> createState() => _OculumLiteTradeDialogState();
}

class _OculumLiteTradeDialogState extends State<OculumLiteTradeDialog> {
  final _giftAmount = TextEditingController();
  final _requestAmount = TextEditingController();
  int? _recipient;
  String? _giving;
  String? _requesting;

  @override
  void dispose() {
    _giftAmount.dispose();
    _requestAmount.dispose();
    super.dispose();
  }

  LiteTradeItem? _item(String? key, TextEditingController amount) =>
      LiteTradeItem.read(key == 'obser' ? 'obser:${amount.text.trim()}' : key);

  String? _availableSelection(
    String? selection,
    List<LiteTradeItem> options, {
    bool optional = false,
  }) =>
      (optional && selection == '') ||
          selection == 'obser' ||
          options.any((item) => item.key == selection)
      ? selection
      : null;

  Widget _itemField(
    String label,
    String? selection,
    List<LiteTradeItem> options,
    bool optional,
    TextEditingController amount,
    ValueChanged<String?> changed,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey((label, selection)),
          initialValue: selection,
          decoration: InputDecoration(labelText: label),
          isExpanded: true,
          items: [
            if (optional)
              const DropdownMenuItem(value: '', child: Text('Niente')),
            const DropdownMenuItem(value: 'obser', child: Text('Obser')),
            for (final item in options)
              DropdownMenuItem(value: item.key, child: Text(item.label)),
          ],
          onChanged: changed,
        ),
        if (selection == 'obser')
          TextField(
            controller: amount,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Quantità di Obser'),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    return AnimatedBuilder(
      animation: session,
      builder: (context, _) {
        final world = session.run;
        final mine = session.host ? 0 : session.localFighter?.id;
        if (world == null || mine == null) {
          return const AlertDialog(
            title: Text('Scambio tra alleati'),
            content: Text('In attesa della partita.'),
          );
        }
        final recipients = [
          if (mine != 0 && world.canTradeBetween(mine, 0)) 0,
          for (final guest in world.coopFighters)
            if (world.canTradeBetween(mine, guest.id)) guest.id,
        ];
        final recipient = recipients.contains(_recipient) ? _recipient : null;
        final offeredOptions = recipient == null
            ? const <LiteTradeItem>[]
            : world.allyTradeInventory(mine);
        final requestedOptions = recipient == null
            ? const <LiteTradeItem>[]
            : world.allyTradeInventory(recipient);
        final giving = _availableSelection(_giving, offeredOptions);
        final requesting = _availableSelection(
          _requesting,
          requestedOptions,
          optional: true,
        );
        final offered = _item(giving, _giftAmount);
        final wanted = _item(requesting, _requestAmount);
        final valid =
            session.canAct &&
            recipient != null &&
            offered != null &&
            (_requesting == null || requesting == '' || wanted != null);
        return AlertDialog(
          title: const Text('Scambio tra alleati'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final trade in world.allyTrades)
                    if (trade.sender == mine || trade.receiver == mine)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                trade.receiver == mine
                                    ? 'Offerta da ${world.allyTradeName(trade.sender)}'
                                    : 'Offerta per ${world.allyTradeName(trade.receiver)}',
                              ),
                              Text(
                                trade.ask == null
                                    ? trade.give.label
                                    : '${trade.give.label} per ${trade.ask!.label}',
                              ),
                              Wrap(
                                spacing: 8,
                                children: [
                                  if (trade.receiver == mine)
                                    FilledButton.tonal(
                                      onPressed:
                                          session.canAct &&
                                              world.canTradeBetween(
                                                trade.sender,
                                                trade.receiver,
                                              )
                                          ? () => session.respondTrade(
                                              trade.id,
                                              accept: true,
                                            )
                                          : null,
                                      child: const Text('Accetta'),
                                    ),
                                  TextButton(
                                    onPressed: session.canAct
                                        ? () => session.respondTrade(
                                            trade.id,
                                            accept: false,
                                          )
                                        : null,
                                    child: Text(
                                      trade.receiver == mine
                                          ? 'Rifiuta'
                                          : 'Ritira',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  if (recipients.isEmpty)
                    const Text(
                      'Avvicinati a un alleato nell’atrio, nel Ristoro o in una sala liberata.',
                    )
                  else ...[
                    DropdownButtonFormField<int>(
                      key: ValueKey(recipient),
                      initialValue: recipient,
                      decoration: const InputDecoration(labelText: 'Alleato'),
                      items: [
                        for (final id in recipients)
                          DropdownMenuItem(
                            value: id,
                            child: Text(world.allyTradeName(id)),
                          ),
                      ],
                      onChanged: (id) => setState(() {
                        _recipient = id;
                        _requesting = null;
                      }),
                    ),
                    if (recipient != null) ...[
                      _itemField(
                        'Offri',
                        giving,
                        offeredOptions,
                        false,
                        _giftAmount,
                        (key) => setState(() => _giving = key),
                      ),
                      _itemField(
                        'Chiedi in cambio',
                        requesting,
                        requestedOptions,
                        true,
                        _requestAmount,
                        (key) => setState(() => _requesting = key),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: valid
                            ? () => session.proposeTrade(
                                recipient,
                                offered,
                                wanted,
                              )
                            : null,
                        child: const Text('Invia offerta'),
                      ),
                    ],
                  ],
                  if (world.message.startsWith('Scambio') ||
                      world.message.startsWith('Offerta inviata'))
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(world.message),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Chiudi'),
            ),
          ],
        );
      },
    );
  }
}
