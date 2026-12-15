import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart' show oculumCopyJsonTree;
import 'package:oculum/widgets/oculum_custom_theme.dart';

void main() {
  testWidgets('reuse artwork bytes during edits and refresh on replacement', (
    tester,
  ) async {
    final first = File('assets/icon/oculum_eye.png').readAsBytesSync();
    final second = File('assets/oculum/obser.png').readAsBytesSync();
    final layer = <String, dynamic>{
      'image': base64Encode(first),
      'x': .5,
      'y': .5,
      'size': .2,
      'opacity': .3,
      'rotation': 0,
    };
    Future<void> render() => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: OculumCustomArtworkLayer(
          preview: {
            'enabled': true,
            'layers': [layer],
          },
        ),
      ),
    );
    MemoryImage provider() =>
        tester.widget<Image>(find.byType(Image)).image as MemoryImage;
    await render();
    final original = provider().bytes;
    expect(original, first);
    for (var i = 1; i <= 30; i++) {
      layer['rotation'] = i / 30;
      await render();
      expect(provider().bytes, same(original));
    }
    layer['image'] = base64Encode(second);
    await render();
    expect(provider().bytes, second);
    expect(provider().bytes, isNot(same(original)));
  });

  test('campaign copies retain legacy JSON and isolate nested edits', () {
    final source = jsonDecode(
      '{"sheets":[{"id":"legacy","portrait":"abc","extra":[null,true,1.5]}],'
      '"discoveries":{"monster":["loot"]}}',
    ) as Map<String, dynamic>;
    final before = jsonEncode(source);
    final copy = oculumCopyJsonTree(source) as Map<String, dynamic>;
    expect(jsonEncode(copy), before);
    copy['sheets'][0]['extra'].add('custom');
    copy['discoveries']['monster'].clear();
    expect(jsonEncode(source), before);
  });
}
