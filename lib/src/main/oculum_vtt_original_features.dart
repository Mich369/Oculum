part of '../../main.dart';

// Coordinates measured on the 560 x 350 previews. Only seed a freshly
// created board. Restoring a saved scene must never recreate deleted walls.
void applyOriginalVttFeatures(OculumVttScene scene, String id) {
  List<double> at(int x, int y) => [x / 560, y / 350];
  void edge(List<int> points) {
    for (var i = 2; i < points.length; i += 2) {
      scene.walls.add(<String, dynamic>{
        'id': '$id-wall-${scene.walls.length}',
        'type': 'wall',
        'a': at(points[i - 2], points[i - 1]),
        'b': at(points[i], points[i + 1]),
        'open': false,
        'secret': false,
        'blocksMovement': true,
        'blocksVision': true,
      });
    }
  }

  void rock(int x, int y, int w, int h) {
    edge([
      x - w,
      y,
      x - w ~/ 2,
      y - h,
      x + w ~/ 2,
      y - h,
      x + w,
      y,
      x + w ~/ 2,
      y + h,
      x - w ~/ 2,
      y + h,
      x - w,
      y,
    ]);
  }

  void light(int x, int y, [int tint = 0xffffbf60]) {
    scene.lights.add(<String, dynamic>{
      'id': '$id-light-${scene.lights.length}',
      'point': at(x, y),
      'radius': 8,
      'colorArgb': tint,
      'intensity': 0.66,
      'enabled': true,
    });
  }

  void mirror(List<int> points) {
    for (final flipX in [false, true]) {
      for (final flipY in [false, true]) {
        edge([
          for (var i = 0; i < points.length; i++)
            i.isEven
                ? (flipX ? 560 - points[i] : points[i])
                : (flipY ? 350 - points[i] : points[i]),
        ]);
      }
    }
  }

  switch (id) {
    case 'postea_discarica':
      rock(201, 119, 32, 18);
      rock(353, 149, 35, 12);
      rock(233, 216, 33, 13);
      mirror([87, 135, 87, 172]);
      mirror([238, 53, 238, 31, 280, 31]);
      for (final x in [87, 473]) {
        light(x, 175, 0xff51c7ff);
      }
      light(280, 333);
      light(280, 30, 0xff80caff);
    case 'rovine_lunari':
      mirror([39, 137, 156, 137, 176, 121, 176, 91, 197, 91, 215, 75, 215, 43]);
      mirror([60, 88, 64, 61, 97, 40]);
      light(280, 175, 0xffc7b1ff);
      for (final x in [90, 470]) {
        for (final y in [65, 285]) {
          light(x, y, 0xffbe86fe);
        }
      }
    case 'dungeon_indaco':
      mirror([26, 38, 26, 118, 36, 140, 75, 140]);
      mirror([126, 140, 151, 140, 168, 120, 168, 65, 161, 39]);
      for (final y in [125, 226]) {
        rock(280, y, 21, 19);
      }
      for (final x in [33, 160, 400, 528]) {
        for (final y in [40, 125, 225, 312]) {
          light(x, y);
        }
      }
    case 'oro_marmo_bianco':
      mirror([2, 120, 85, 120, 85, 65, 104, 50, 235, 50, 235, 19]);
      for (final x in [175, 385]) {
        for (final y in [103, 249]) {
          rock(x, y, 10, 9);
          light(x, y);
        }
      }
      for (final x in [138, 422]) {
        rock(x, 176, 10, 10);
        light(x, 176);
      }
    case 'pietra_nera':
      mirror([88, 123, 97, 101, 132, 82, 230, 82]);
      mirror([40, 134, 40, 175]);
      mirror([89, 119, 117, 129, 117, 149, 130, 149]);
      rock(275, 170, 31, 18);
      rock(190, 134, 18, 11);
      rock(341, 205, 15, 10);
      light(280, 82, 0xffa5bdff);
      light(280, 268, 0xffa5bdff);
    case 'radura_elementale':
      edge([172, 144, 194, 128, 238, 114]);
      edge([353, 124, 393, 129, 421, 136]);
      edge([269, 209, 309, 194, 352, 191]);
      edge([406, 245, 488, 218]);
      edge([55, 246, 80, 219, 127, 201]);
      light(134, 49, 0xffff6622);
      light(429, 48, 0xff6fcfff);
      light(466, 246, 0xffed86ff);
    case 'nuvole_quiete':
      edge([
        85,
        151,
        113,
        106,
        82,
        102,
        58,
        87,
        69,
        53,
        116,
        29,
        181,
        45,
        190,
        75,
        242,
        80,
        277,
        62,
      ]);
      edge([
        329,
        55,
        397,
        54,
        445,
        43,
        421,
        107,
        473,
        118,
        506,
        105,
        535,
        140,
        534,
        173,
        481,
        202,
        450,
        215,
        426,
        279,
      ]);
      edge([
        393,
        293,
        336,
        267,
        303,
        291,
        253,
        278,
        183,
        290,
        137,
        266,
        126,
        222,
        72,
        210,
        90,
        170,
      ]);
      rock(128, 62, 15, 9);
      rock(494, 168, 15, 9);
      light(128, 62);
      light(494, 168);
      light(281, 239, 0xffffead5);
  }
}
