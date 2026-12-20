part of '../../main.dart';

// Authored in source-image pixels. Store only normalized endpoints in the
// scene so resizing or changing the grid never displaces a physical barrier.
void applyAtlasVttFeatures(OculumVttScene scene, String id) {
  List<double> point(num x, num y) => [
    (x / 1586).clamp(0.0, 1.0).toDouble(),
    (y / 992).clamp(0.0, 1.0).toDouble(),
  ];

  void wall(num x, num y, num endX, num endY, {bool solid = true}) {
    scene.walls.add({
      'id': oculumVttGenerateId('wall'),
      'type': 'wall',
      'a': point(x, y),
      'b': point(endX, endY),
      'open': false,
      'secret': false,
      'blocksMovement': true,
      'blocksVision': solid,
    });
  }

  void box(num x, num y, num w, num h) {
    final a = x - w / 2, b = x + w / 2, c = y - h / 2, d = y + h / 2;
    wall(a, c, b, c);
    wall(b, c, b, d);
    wall(b, d, a, d);
    wall(a, d, a, c);
  }

  void edge(List<(int, int)> vertices) {
    for (var i = 1; i < vertices.length; i++) {
      final (x, y) = vertices[i - 1];
      final (a, b) = vertices[i];
      wall(x, y, a, b, solid: false);
    }
  }

  void light(num x, num y, int color, [double radius = 7]) {
    scene.lights.add({
      'id': oculumVttGenerateId('light'),
      'point': point(x, y),
      'colorArgb': color,
      'radius': radius,
      'intensity': 0.55,
      'enabled': true,
    });
  }

  const amber = 0xffffc467, ice = 0xff89e4ff, ember = 0xffff6d37;
  switch (id) {
    case 'mezzano_01':
      for (final (x, y) in [(380, 322), (1182, 650)]) {
        box(x, y, 150, 92);
        light(x + 40, y, amber, 4);
      }
      for (final (x, y) in [(584, 771), (993, 210), (209, 658)]) {
        box(x + 80, y, 180, 76);
      }
    case 'nuvole_rocciose_01':
    case 'nuvole_tempesta_01':
      final storm = id == 'nuvole_tempesta_01';
      if (storm) {
        edge([
          (64, 480),
          (113, 277),
          (299, 192),
          (459, 258),
          (543, 419),
          (682, 419),
          (760, 281),
          (891, 215),
          (1022, 314),
          (1110, 404),
          (1210, 404),
          (1290, 231),
          (1434, 188),
          (1561, 325),
        ]);
        edge([
          (64, 480),
          (120, 663),
          (303, 750),
          (430, 680),
          (543, 561),
          (682, 561),
          (772, 697),
          (947, 753),
          (1094, 543),
          (1210, 543),
          (1290, 662),
          (1472, 690),
          (1561, 550),
          (1561, 325),
        ]);
        light(272, 731, ice, 12);
        light(1084, 185, ice, 13);
        light(1510, 684, ice, 12);
      } else {
        edge([
          (51, 389),
          (113, 164),
          (306, 101),
          (463, 179),
          (511, 354),
          (575, 354),
          (642, 257),
          (791, 195),
          (973, 296),
          (1040, 486),
          (1095, 486),
          (1177, 347),
          (1334, 277),
          (1490, 348),
          (1568, 576),
        ]);
        edge([
          (51, 389),
          (100, 573),
          (264, 679),
          (448, 619),
          (517, 482),
          (562, 482),
          (632, 717),
          (800, 801),
          (982, 719),
          (1031, 616),
          (1087, 616),
          (1144, 780),
          (1316, 875),
          (1476, 814),
          (1568, 576),
        ]);
      }
      for (final (x, y)
          in storm
              ? [(273, 305), (1326, 564), (881, 368)]
              : [(242, 233), (1360, 692), (840, 284), (754, 716)]) {
        box(x, y, 74, 45);
        light(x, y, amber, 5);
      }
    case 'affogato_01':
      for (final (x, y) in [(290, 336), (465, 691), (1185, 229), (1302, 578)]) {
        final side = x < 700 ? -1 : 1;
        edge([
          (x + side * 87, y - 118),
          (x + side * 145, y - 47),
          (x + side * 146, y + 53),
          (x + side * 78, y + 123),
        ]);
      }
      for (final (x, y) in [(425, 265), (1122, 714), (723, 182)]) {
        box(x, y, 90, 90);
        light(x, y, amber);
      }
    case 'sacro_01':
      for (final y in [92, 900]) {
        for (final x in [206, 1380]) {
          box(x, y, 412, 95);
        }
        box(793, y, 378, 48);
      }
      for (final x in [454, 1132]) {
        for (final y in [267, 490, 723]) {
          box(x, y, 83, 83);
          light(x, y, amber);
        }
      }
    case 'angelico_01':
      for (final (x, y) in [(263, 531), (793, 496), (1323, 441)]) {
        for (final dy in [-1, 1]) {
          for (final dx in [-1, 1]) {
            box(x + dx * 139, y + dy * 224, 68, 68);
          }
          light(x, y + dy * 262, amber);
        }
      }
      for (final x in [530, 1055]) {
        for (final y in [405, 587]) {
          wall(x - 106, y, x + 106, y, solid: false);
        }
      }
    case 'oblio_01':
      for (final (x, y) in [
        (289, 218),
        (349, 678),
        (1090, 343),
        (1225, 763),
        (771, 165),
      ]) {
        box(x, y, 255, 67);
      }
      light(738, 512, 0xffbd91ff, 11);
    case 'isole_01':
      for (final (x, y) in [(281, 390), (1196, 565), (1324, 835)]) {
        box(x, y, 159, 94);
        light(x, y, amber);
      }
      edge([
        (30, 443),
        (70, 170),
        (283, 48),
        (484, 100),
        (605, 352),
        (857, 352),
        (1083, 268),
        (1358, 312),
        (1586, 467),
      ]);
      edge([
        (30, 443),
        (184, 622),
        (437, 650),
        (870, 650),
        (1016, 924),
        (1320, 971),
        (1553, 867),
        (1586, 467),
      ]);
    case 'sotterraneo_01':
      for (final (x, y) in [(293, 665), (862, 375), (1283, 659)]) {
        box(x, y, 110, 97);
      }
      for (final (x, y) in [(212, 279), (650, 777), (1380, 252)]) {
        box(x, y, 95, 95);
        light(x, y, 0xff57efd9);
      }
    case 'sotterraneo_maggiore_01':
      for (final (x, y) in [(512, 382), (1068, 638)]) {
        edge([
          (x - 144, y),
          (x - 85, y - 105),
          (x + 85, y - 105),
          (x + 144, y),
          (x + 85, y + 105),
          (x - 85, y + 105),
          (x - 144, y),
        ]);
        light(x, y, 0xffddec61, 12);
      }
    case 'demoniaco_01':
      for (final (x, y) in [(305, 280), (550, 722), (937, 278), (1353, 638)]) {
        box(x, y - 18, 122, 127);
        light(x, y, ember, 9);
      }
    case 'shadow_hell_01':
      edge([
        (0, 308),
        (201, 308),
        (210, 147),
        (315, 13),
        (471, 7),
        (588, 139),
        (565, 308),
        (1586, 308),
      ]);
      edge([
        (0, 680),
        (974, 680),
        (969, 826),
        (1080, 974),
        (1316, 983),
        (1396, 795),
        (1352, 680),
        (1586, 680),
      ]);
      for (final y in [281, 705]) {
        for (final x in [133, 650, 901, 1428]) {
          box(x, y, 66, 66);
          light(x, y, 0xffcb70ff);
        }
      }
    case 'diabolico_01':
      for (final x in [202, 1384]) {
        for (final y in [213, 791]) {
          box(x, y, 128, 128);
          light(x, y, ember);
        }
      }
      for (final x in [659, 927]) {
        for (final y in [138, 854]) {
          box(x, y, 113, 276);
        }
      }
    case 'vero_inferno_01':
      for (final (x, y) in [(299, 803), (671, 270), (1026, 546), (1345, 158)]) {
        box(x, y, 109, 109);
        light(x, y, ember, 9);
      }
      edge([
        (0, 441),
        (76, 425),
        (244, 363),
        (350, 392),
        (391, 250),
        (493, 174),
        (383, 129),
        (299, 80),
        (222, 14),
        (225, 0),
      ]);
      edge([
        (680, 0),
        (648, 45),
        (628, 116),
        (779, 120),
        (932, 243),
        (1021, 82),
        (1199, 17),
        (1383, 4),
        (1561, 47),
        (1586, 63),
      ]);
      edge([
        (0, 919),
        (69, 933),
        (236, 926),
        (388, 889),
        (499, 796),
        (527, 747),
        (572, 789),
        (1006, 798),
        (1106, 586),
        (1178, 626),
        (1399, 698),
        (1586, 637),
      ]);
    case 'caramella_01':
      for (final (x, y) in [(317, 290), (553, 716), (988, 256), (1304, 654)]) {
        box(x - 37, y, 178, 98);
        light(x - 75, y, 0xffffa7cb);
      }
    case 'morti_01':
      for (final x in [295, 529, 1056, 1290]) {
        for (final y in [203, 398, 644, 821]) {
          box(x, y, 87, 136);
        }
      }
      for (final y in [181, 819]) {
        box(793, y, 240, 178);
        for (final x in [692, 894]) {
          light(x, y, 0xff55eadb);
        }
      }
    case 'ghiaccio_01':
      for (final (x, y) in [(223, 457), (613, 270), (801, 791), (1257, 490)]) {
        box(x, y, 102, 107);
        light(x, y, ice, 9);
      }
    case 'deserto_divoratore_01':
      for (final (x, y) in [(271, 688), (1214, 277)]) {
        edge([
          (x - 128, y),
          (x - 81, y - 97),
          (x + 81, y - 97),
          (x + 128, y),
          (x + 81, y + 97),
          (x - 81, y + 97),
          (x - 128, y),
        ]);
        light(x, y, 0xffffda68, 9);
      }
      for (final (x, y) in [(604, 120), (1101, 883), (1542, 411), (70, 220)]) {
        box(x, y, 85, 83);
      }
    case 'reame_cristallo_01':
      for (final (x, y) in [(311, 385), (621, 644), (1212, 457)]) {
        box(x, y, 96, 96);
        light(x, y, 0xff91ffd5, 9);
      }
    case 'orea_zalira_01':
      for (final (x, y) in [(240, 465), (647, 664), (1034, 287), (1432, 509)]) {
        box(x, y, 102, 100);
        light(x, y, amber);
      }
    case 'carne_viva_01':
      edge([
        (0, 312),
        (114, 278),
        (67, 183),
        (238, 173),
        (346, 134),
        (511, 152),
        (635, 139),
        (759, 105),
        (898, 101),
        (1022, 132),
        (1149, 147),
        (1336, 126),
        (1482, 151),
        (1540, 218),
        (1586, 232),
      ]);
      edge([
        (0, 717),
        (81, 725),
        (67, 809),
        (246, 814),
        (366, 841),
        (497, 857),
        (605, 918),
        (760, 869),
        (904, 914),
        (1010, 841),
        (1173, 868),
        (1245, 804),
        (1397, 798),
        (1524, 697),
        (1586, 676),
      ]);
      for (final (x, y) in [(320, 440), (841, 623), (1190, 354)]) {
        box(x, y, 127, 121);
        light(x, y, 0xfffa2948);
      }
    case 'lost_town_alta_01':
      for (final y in [85, 907]) {
        box(793, y, 1586, 117);
        for (var x = 121; x < 1551; x += 220) {
          light(x, y == 85 ? 148 : 844, amber, 6);
        }
      }
      for (final x in [202, 1384]) {
        for (final y in [351, 641]) {
          box(x, y, 117, 127);
        }
      }
    case 'lost_town_bassa_01':
      for (final x in [85, 388, 1178, 1491]) {
        for (final y in [122, 870]) {
          box(x, y, 249, 217);
        }
      }
      for (final (x, y) in [(456, 333), (1127, 649)]) {
        box(x, y, 105, 98);
        light(x, y, 0xffadf052, 11);
        box(x, y < 500 ? 256 : 747, 90, 102);
      }
      for (final (x, y) in [(154, 493), (1396, 481), (749, 287), (855, 727)]) {
        box(x, y, 76, 48);
      }
  }
}
