import 'package:flutter/material.dart';

import '../game/oculum_lite_run.dart';

Future<LiteReysercthMod?> showLiteReysercth(
  BuildContext context,
  LiteRun run, {
  LiteCoopFighter? fighter,
}) {
  final price = run.raysertchPrice(fighter);
  final balance = fighter?.obser ?? run.obser;
  final discount = run.hasRaysertchDiscount(fighter);
  return showDialog<LiteReysercthMod>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: const Text(liteResertchWorkshopLabel),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Disponibili $balance Obser'),
            if (discount)
              const Text(
                'Vittoria sullo Scienziato Pazzo · sconto del '
                '${LiteReysercthMod.discountPercent}%',
              ),
            const SizedBox(height: 10),
            for (final choice in LiteReysercthMod.forSale)
              ListTile(
                title: Text('${choice.label} · $price Obser'),
                subtitle: Text(choice.description),
                trailing: const Icon(Icons.arrow_forward),
                enabled: balance >= price,
                onTap: balance >= price
                    ? () => Navigator.pop(context, choice)
                    : null,
              ),
            if (balance < price) const Text('Obser insufficienti.'),
            const Text('Un impianto a combattente, valido per tutta la run.'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Più tardi'),
        ),
      ],
    ),
  );
}
