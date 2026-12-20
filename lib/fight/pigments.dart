part of 'motion.dart';

/// The value range belongs to the material, never to the team. The dark
/// edge, body, reflected light and paper glint stay separate at small sizes.
enum InkBrush {
  fire,
  swell,
  gust,
  fork,
  vein,
  facet,
  leaf,
  fang,
  vapor,
  crescent,
  star,
  chime,
  edge,
  feather,
}

class Pigment {
  const Pigment(this.brush, this.shade, this.body, this.light, this.paper);
  final InkBrush brush;
  final Color shade, body, light, paper;
}

// Preserve the canonical ID, including old sheets using "caos" and "fango".
// An untyped technique uses its owner's colours instead of guessing an element.
// dart format off
const fightPigments = <String, Pigment>{
  'fuoco': Pigment(InkBrush.fire, Color(0xff92260f), Color(0xfff36025), Color(0xffffb354), Color(0xffffefb5)),
  'lava': Pigment(InkBrush.fire, Color(0xff641123), Color(0xfff43a13), Color(0xffff8317), Color(0xffffdf62)),
  'diabolico': Pigment(InkBrush.fire, Color(0xff80213e), Color(0xffff752a), Color(0xffffb127), Color(0xffffeb9a)),
  'demoniaco': Pigment(InkBrush.fang, Color(0xff550f43), Color(0xffff3654), Color(0xffff7c45), Color(0xffffd69f)),
  'esplosivo': Pigment(InkBrush.fork, Color(0xff9c310d), Color(0xffff8a15), Color(0xffffc337), Color(0xfffff0a9)),
  'solare': Pigment(InkBrush.fire, Color(0xffb24b14), Color(0xffffbc28), Color(0xffffdc5d), Color(0xfffff7ce)),
  'acqua': Pigment(InkBrush.swell, Color(0xff153b91), Color(0xff239fff), Color(0xff4eedff), Color(0xffe7fbff)),
  'gelo': Pigment(InkBrush.facet, Color(0xff2858aa), Color(0xff79dffd), Color(0xffb4ffff), Color(0xfff3fffb)),
  'vento': Pigment(InkBrush.gust, Color(0xff1b806e), Color(0xff76edcd), Color(0xffbffff1), Color(0xfffbfff4)),
  'nuvola': Pigment(InkBrush.vapor, Color(0xff52699a), Color(0xffa2c8e8), Color(0xffd4e8ff), Color(0xfffff6e5)),
  'fulmine': Pigment(InkBrush.fork, Color(0xffa6490b), Color(0xffffdc26), Color(0xfffff777), Color(0xffffffe7)),
  'terra': Pigment(InkBrush.facet, Color(0xff683221), Color(0xffd59756), Color(0xffffcd85), Color(0xffffedb5)),
  'roccia': Pigment(InkBrush.facet, Color(0xff454451), Color(0xffaca394), Color(0xffdec99d), Color(0xffffefce)),
  'fango': Pigment(InkBrush.vein, Color(0xff4f3027), Color(0xffb37643), Color(0xffdfb67b), Color(0xffffe6a8)),
  'cenere': Pigment(InkBrush.vapor, Color(0xff533c49), Color(0xffbaaca7), Color(0xffff9662), Color(0xffffdfc1)),
  'natura': Pigment(InkBrush.leaf, Color(0xff174e37), Color(0xff93d543), Color(0xffc3f554), Color(0xfffff7b3)),
  'pianta': Pigment(InkBrush.leaf, Color(0xff0d6252), Color(0xff38d56d), Color(0xffabe948), Color(0xffffef95)),
  'radice': Pigment(InkBrush.fang, Color(0xff633526), Color(0xffc98e42), Color(0xffb6d756), Color(0xffe2ff91)),
  'cura': Pigment(InkBrush.leaf, Color(0xff077444), Color(0xff54ff84), Color(0xff9dff96), Color(0xffeaffe0)),
  'veleno': Pigment(InkBrush.vein, Color(0xff561384), Color(0xffc653f0), Color(0xfff48afa), Color(0xfff4ffad)),
  'acido': Pigment(InkBrush.vein, Color(0xff347831), Color(0xffb8fc2d), Color(0xffeaff63), Color(0xffffffce)),
  'sangue': Pigment(InkBrush.vein, Color(0xff740925), Color(0xffee2444), Color(0xffff6656), Color(0xffffbf94)),
  'osso': Pigment(InkBrush.fang, Color(0xff76604d), Color(0xffdfc79c), Color(0xffffe5b6), Color(0xfffff9df)),
  'corrotto': Pigment(InkBrush.vein, Color(0xff352247), Color(0xffa269be), Color(0xffc687be), Color(0xffe9f59b)),
  'nonmorto': Pigment(InkBrush.vapor, Color(0xff254338), Color(0xff83b67d), Color(0xffc1db8a), Color(0xfff4edaa)),
  'necrotico': Pigment(InkBrush.vapor, Color(0xff2d1f42), Color(0xff6ab581), Color(0xff91f5b2), Color(0xffe9ffc9)),
  'bestiale': Pigment(InkBrush.fang, Color(0xff6d2119), Color(0xffe66439), Color(0xfffabd77), Color(0xffffefd7)),
  'slime': Pigment(InkBrush.swell, Color(0xff186354), Color(0xff6fe088), Color(0xffb6ff88), Color(0xfff0ffcf)),
  'taglio': Pigment(InkBrush.edge, Color(0xff84323e), Color(0xffff715d), Color(0xffffcd99), Color(0xffffffea)),
  'perforante': Pigment(InkBrush.edge, Color(0xff366b87), Color(0xff8ddbf4), Color(0xffd9f4ff), Color(0xffffffff)),
  'contundente': Pigment(InkBrush.facet, Color(0xff783520), Color(0xffe79759), Color(0xffffd486), Color(0xfffff2d0)),
  'fisico': Pigment(InkBrush.edge, Color(0xff5c514c), Color(0xffddb48c), Color(0xffffdbad), Color(0xfffff7d8)),
  'metallo': Pigment(InkBrush.edge, Color(0xff38435e), Color(0xffabbcd5), Color(0xffe8f2ff), Color(0xfffafcff)),
  'postea': Pigment(InkBrush.facet, Color(0xff276d6e), Color(0xff67c29f), Color(0xffb7e6bd), Color(0xffffe8a4)),
  'cristallo': Pigment(InkBrush.facet, Color(0xff5c48a3), Color(0xffb599ff), Color(0xff80eaff), Color(0xffffeaff)),
  'tecnologia': Pigment(InkBrush.chime, Color(0xff1b4e89), Color(0xff29f0ff), Color(0xff92fbff), Color(0xffd4ffff)),
  'laser': Pigment(InkBrush.edge, Color(0xff8d1741), Color(0xffff2959), Color(0xffff80a1), Color(0xfffff1ff)),
  'proiettile': Pigment(InkBrush.edge, Color(0xffa05227), Color(0xfff4b564), Color(0xffffcd85), Color(0xfffff4d0)),
  'radiazione': Pigment(InkBrush.chime, Color(0xff628c08), Color(0xffe7ff38), Color(0xfffffb92), Color(0xffffffe0)),
  'plasma': Pigment(InkBrush.fork, Color(0xff60178b), Color(0xffff54ce), Color(0xffffa0e3), Color(0xffffedff)),
  'sonoro': Pigment(InkBrush.chime, Color(0xff423e98), Color(0xff8e9dfd), Color(0xff81dffa), Color(0xfff1ffff)),
  'vapium': Pigment(InkBrush.vapor, Color(0xff304c80), Color(0xff69b7c9), Color(0xfff8ce9a), Color(0xffffeed1)),
  'oculum': Pigment(InkBrush.crescent, Color(0xff491987), Color(0xffb071ff), Color(0xffe0bafe), Color(0xffffedd0)),
  'stella': Pigment(InkBrush.star, Color(0xff994763), Color(0xffffaf68), Color(0xffffdc92), Color(0xfffffee4)),
  'lunare': Pigment(InkBrush.crescent, Color(0xff39438e), Color(0xffa6b6ff), Color(0xffcce3ff), Color(0xfffffbf4)),
  'tempo': Pigment(InkBrush.chime, Color(0xff915421), Color(0xfff8c571), Color(0xffffea9e), Color(0xffd7fff7)),
  'spazio': Pigment(InkBrush.crescent, Color(0xff28225a), Color(0xff646aeb), Color(0xffa594ff), Color(0xffd3faff)),
  'gravita': Pigment(InkBrush.crescent, Color(0xff361a62), Color(0xff8757d9), Color(0xffcd8dff), Color(0xffffd6f9)),
  'vuoto': Pigment(InkBrush.vapor, Color(0xff121330), Color(0xff5b4ca6), Color(0xffa599ff), Color(0xffe8f4ff)),
  'sogno': Pigment(InkBrush.swell, Color(0xff694086), Color(0xffff9ee3), Color(0xffe2b1ff), Color(0xffffefd2)),
  'caos': Pigment(InkBrush.fork, Color(0xff4a1279), Color(0xffe048f6), Color(0xffff7d88), Color(0xffffe8af)),
  'psichico': Pigment(InkBrush.chime, Color(0xff752c6c), Color(0xffe379b1), Color(0xffff9ddf), Color(0xfffff1fc)),
  'magia': Pigment(InkBrush.star, Color(0xff473594), Color(0xff9670f0), Color(0xffff99ec), Color(0xffffebff)),
  'energia': Pigment(InkBrush.fork, Color(0xff296390), Color(0xff4af5d9), Color(0xffa5fcf2), Color(0xffffffde)),
  'spirituale': Pigment(InkBrush.feather, Color(0xff226361), Color(0xff6cdebb), Color(0xffcdffd7), Color(0xfffff8d3)),
  'oscuro': Pigment(InkBrush.vapor, Color(0xff30184b), Color(0xff8f4dca), Color(0xffcd74ff), Color(0xffffbde7)),
  'sacro': Pigment(InkBrush.feather, Color(0xffbc6c28), Color(0xfffed373), Color(0xffffedb0), Color(0xfffffff4)),
  'angelico': Pigment(InkBrush.feather, Color(0xff8b8886), Color(0xfff8e8ce), Color(0xfffff2bd), Color(0xfffffffc)),
  'maledizione': Pigment(InkBrush.fang, Color(0xff52103f), Color(0xffdb357c), Color(0xfffe82a9), Color(0xffffd5ec)),
  'benedizione': Pigment(InkBrush.star, Color(0xffc87543), Color(0xfff5df84), Color(0xfffff2b1), Color(0xffffffed)),
  'vero': Pigment(InkBrush.star, Color(0xff796f63), Color(0xfffffcf4), Color(0xffffefca), Color(0xffffffff)),
  'sconosciuto': Pigment(InkBrush.gust, Color(0xff475159), Color(0xffa0adad), Color(0xffd5e1da), Color(0xfff4efdc)),
};
// dart format on
