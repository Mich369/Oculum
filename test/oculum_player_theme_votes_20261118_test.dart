import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/pages/oculum_dungeon/monster_book.dart';
import 'package:oculum/widgets/oculum_approved_theme_art.dart';
import 'package:oculum/widgets/oculum_custom_theme.dart';
import 'package:oculum/widgets/oculum_goth_ornaments.dart';
import 'package:oculum/widgets/oculum_monster_theme.dart';
import 'package:oculum/widgets/oculum_narrative_background.dart';
import 'package:oculum/widgets/oculum_theme_asset_packs.dart';
import 'package:oculum/widgets/oculum_theme_presentation.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'oculum_theme_effects_portrait_test.dart' as fixtures;

typedef _Vote = ({
  String id,
  String slot,
  String sha256,
  String originalSha256,
});

const _angelicoPhone =
    'assets/oculum/theme_stories/webp/element_pack_angelico_mobile_canon_20261124_f_b17b8d78.webp';

// Frozen user choices received on 18 November, independent of local gallery
// files, Downloads or generated manifests. Each prior source stays intact.
const _votes = <_Vote>[
  (
    id: 'abyssal_tide',
    slot: 'D',
    sha256: 'dc86d3759b13adfae5da531b0d1e61444c77c44b14a78dff60c8c33d0a7a0a7a',
    originalSha256:
        '108b0699b3dac76c17ab1c38408d6197adfdbd60c7d639469e121901ab7b06bd',
  ),
  (
    id: 'benedict',
    slot: 'A',
    sha256: '8007de516b665b933a84f0aed3283f2e4254099e84b7023fdf33df538b70fc37',
    originalSha256:
        '1c6356047fb44db63e26beebff2e29d55a0b8b8601d0080261fd8506e5931a56',
  ),
  (
    id: 'blood_court',
    slot: 'A',
    sha256: 'e614e4271977b073d0043248b1437fff43296f38c5e090a31cecda8875542f62',
    originalSha256:
        '36f16d0e74c65352d96fdf9bc7c42366c4cd8316a96d19e70b01c74459ff5f59',
  ),
  (
    id: 'bolted_black_iron',
    slot: 'D',
    sha256: 'd59878f7d28740a4a0d283ed49563d37d565f38a55142b149902884a08cae17f',
    originalSha256:
        '3358f7791393de7b97f99cfbefb335664ebcd630115120666c9d198c0fd2587c',
  ),
  (
    id: 'bone_saint',
    slot: 'A',
    sha256: '45867a79cfb50e40de3af84cb79a2f91de9fe5de7f40cdb789190daa2fa79c0a',
    originalSha256:
        '1841be7bf18920087d8fce99544b5d0b7b469db0d1b3e2867b8fd30c61e5b092',
  ),
  (
    id: 'cell_crimson_run',
    slot: 'F',
    sha256: 'b398b69cbd75a2401502f4e9bcb0ce121a40a3d6eeaad534f389695658d70953',
    originalSha256:
        'a96672404635d40ce3cade5984f6a60875517148d9faa837a3dfa73ee8f38541',
  ),
  (
    id: 'element_pack_acido',
    slot: 'B',
    sha256: 'ac4df5aebc0d246eaf774fa2a338b451a1183a800d216e51553a957d08fd5728',
    originalSha256:
        '44b128cc67db381418522d4a42129525d2451fb9028d1323a98a129b4da187ce',
  ),
  (
    id: 'element_pack_angelico',
    slot: 'D',
    sha256: 'db1a1e098a6b971db919664abeeb5972a9e0a8a346b2824eae5fa08f9da82f25',
    originalSha256:
        '2da8ea44582e1a2b51263cfc8468f4331b87678ea90ede1607716edd0370ebc8',
  ),
  (
    id: 'element_pack_esplosivo',
    slot: 'D',
    sha256: '8ccf2c04c79f3fbea3d8a956fbfdc1bcb1ac05083734d7d44a8cfa83e9e65cc9',
    originalSha256:
        'dd60c98bec3be317ef2e5b56005c7879114accca23e53007f3acc8dee108c5ac',
  ),
  (
    id: 'element_pack_postea',
    slot: 'B',
    sha256: '2ebd66f10ac0e57ef906270290ce900207fd39fe34e3662cdfdc80b3bb7e991f',
    originalSha256:
        '5d68b73aa526534bf3239d2acc41c2e966a73cb338e6757426b899124a82c3da',
  ),
  (
    id: 'element_pack_proiettile',
    slot: 'A',
    sha256: '4e39892377ccf8f71c06c78eb2ed86f601af9a9125c2c77a51142c7070f4de07',
    originalSha256:
        '1dfeef59ecf84397a9ebc9a310059f20c33c411f3df93cdb8ff14586d7fc5b2b',
  ),
  (
    id: 'element_pack_radiazione',
    slot: 'D',
    sha256: '21ace57d812335b05cceb72e8cfb75352c31847eed30f29fc14367d29feb01fc',
    originalSha256:
        '1d9063788680d13304eb1d5005837eb6cb7ec98e12e7d194ab0ee89d33ea079e',
  ),
  (
    id: 'element_pack_radice',
    slot: 'D',
    sha256: '2a24b13069616afbb6137aeb37ac11f411b428f6b3b01257c2d78cde278c32f2',
    originalSha256:
        '6b7305299fde4ac45e9723472795d7172c7c854700a2f10ce55fa0ca7b4a8433',
  ),
  (
    id: 'element_pack_spazio',
    slot: 'D',
    sha256: 'a7620466e47101586f1b2a8967cc57e8cb317bc4a238489d5e8fabae50e96ccf',
    originalSha256:
        '65a1cb0cba696af87601263b2b3f6e6d585ff8ea09db59e80aeb1ce99919a6f4',
  ),
  (
    id: 'element_pack_tempo',
    slot: 'B',
    sha256: '62c9fe859692ce88a76bf2eda2a9ec6a2dc4bfece8fb45086c1100181d402bd5',
    originalSha256:
        '43c1200f066d15a492108069f5ed99847981fce30978549a0141b20998588767',
  ),
  (
    id: 'element_pack_veleno',
    slot: 'B',
    sha256: 'a5cef01553ea546870edf1e71d62e8f221771d2b6d91d60f3af35788b30866f3',
    originalSha256:
        'afea717ec1942a0ea3b014f6118f17413431784a53bd8d13f5169eda599b2d44',
  ),
  (
    id: 'home_canva_spirit_duelist',
    slot: 'B',
    sha256: '89d19026c55061c659d6965d9887461e210388d2ad09efc85e2e0504d067f926',
    originalSha256:
        '544b1fa54054e59621957a997eaa9141d69b51864e16a0dce37e9fbda4a7a362',
  ),
  (
    id: 'home_cathedral_eye',
    slot: 'E',
    sha256: '41839ab5463cb815833d7037fa5c55083e79aa490e61f38e0fcf66150f382463',
    originalSha256:
        '1c281396d2521976f48ce3fdafc758c81cbca1da65afb82c781e2ef36b7597ed',
  ),
  (
    id: 'hoshy_cosmic_cat',
    slot: 'D',
    sha256: '9802ff9d59c112964d982c1239212c317a77ecce2706a16c5fc0ce40a3596c2c',
    originalSha256:
        'bb3054753340a3a236541b3d065ff8d515557ef3570f3a14e5f9ac6272d929b7',
  ),
  (
    id: 'karma_duality',
    slot: 'B',
    sha256: 'b7cd5b146e662560e12a432ede1d9afafab728e6640c9a7b637d43d9fddae814',
    originalSha256:
        '875360c774b2e6f0eb15a804c2943ec28e5c418300c2408d1c2ce3983c3bda61',
  ),
  (
    id: 'lunar_eclipse',
    slot: 'F',
    sha256: '89c626557afe36df34a9f6976040dba7cf880d12aeaea06b9f8c841107afa0d1',
    originalSha256:
        '438fe2b71b2cf3ed1e3c6538db8a9fe76386113f058f8e922e4af24da4c6d730',
  ),
  (
    id: 'meadow_sprite',
    slot: 'B',
    sha256: '20ad125af4c30b0ba6798d789df3f669307991bd7969bc07a86ccf637678be00',
    originalSha256:
        '9ebec6f555f0c5830e1128e0bf5101dc1bc7120db01fb796a39a850dcedcbfae',
  ),
  (
    id: 'moon_iron',
    slot: 'E',
    sha256: '4ab89f48e4def99f07aedc4edf6d081deb14c4452bc04b4956349786efd49184',
    originalSha256:
        'e9e04f99656e9a7286087ede94811ae498236f7e7087a0ba47e040307ab15a6b',
  ),
  (
    id: 'obsidian_sigil',
    slot: 'E',
    sha256: '91693ee8a0c63cf3a1d26d976b63b93d9e44353f8c137e34eff4242d8d27b95f',
    originalSha256:
        '64105bfb99b34be7aaab33f38a3fc4590753237aa8da37f0453ec410f227fe94',
  ),
  (
    id: 'phobia_dark',
    slot: 'D',
    sha256: '9fc04a9f09a1787e8cff5052323a635104d2ded1092281fccf978c12734825ff',
    originalSha256:
        'c860ba589b303594848875ca404181c167f57dbb09cf6ed25c9be5f4fdfac5b9',
  ),
  (
    id: 'restyle_lume',
    slot: 'B',
    sha256: '5200a706315fe58e04aeb51caf30cee151ae282f31c3980f81827b1af30c07c9',
    originalSha256:
        '7411a78cb6608607b6f468da44340941739552cd48b27bead84ceffb8113c8a6',
  ),
  (
    id: 'restyle_sogno',
    slot: 'A',
    sha256: 'f2f4d7244b79bd30666831c40cf794956c96d3fe63ceaa959e7b97e33f847270',
    originalSha256:
        'ebb6830360afb018a8b9f59ef57350dfe2fa80ebcf5e2fcd32340113d783cbb8',
  ),
  (
    id: 'solar_reliquary',
    slot: 'B',
    sha256: '81f72337c7332fe7452d7bb04b2ae424c19507395eda6bc936b0071592adcd96',
    originalSha256:
        '1ce6dbbda13c840b0e3d722f933cb1c236d6d0bf01e74da0d7afaf369eae0d36',
  ),
  (
    id: 'vervain_gothic',
    slot: 'B',
    sha256: '97839b7a41e028d49e9cc743c6d5379dae28ac9b41ee0b63c28a538d18a574e8',
    originalSha256:
        '3f1fbe79f726fbbca1a5c691ab266ce54b9645fdfbfa1dc412709dfbc9e623ed',
  ),
  (
    id: 'void_liturgy',
    slot: 'B',
    sha256: '65550dd8e108a44fed6bdc2e2ba3a9e6b876e73b1d6d2e34b7743f8ee00ad8a5',
    originalSha256:
        '64ece07f507ae93dc256a67947f9d2d49f3d06e0472961de4d2fc876f707a11b',
  ),
];

String _votedPath(_Vote vote) =>
    'assets/oculum/theme_stories/webp/${vote.id}_canon_20261118_'
    '${vote.slot.toLowerCase()}_${vote.sha256.substring(0, 8)}.webp';

Future<void> _expectDigest(String asset, String expected) async {
  final data = await rootBundle.load(asset);
  final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  final digest = SHA256Digest()
      .process(bytes)
      .map((value) => value.toRadixString(16).padLeft(2, '0'))
      .join();
  expect(digest, expected, reason: asset);
}

const _november28Votes = <_Vote>[
  (
    id: 'element_pack_vapium',
    slot: 'A',
    sha256: '0fd2c9cb3ec45f8dc7fcd919c370831deebcdc7c930ab2176f6aad2dadc77cbf',
    originalSha256:
        '9e26611f6da589028a4cac22b5fe418bf86b2e20933605c5a92513b1e0f13446',
  ),
  (
    id: 'element_pack_vero',
    slot: 'D',
    sha256: 'fc2e20ff9ce61adb11cfb5c8750ba725a9f2e641a5334e395613ae73b1abe0a2',
    originalSha256:
        'd3d26a76ed50c598ecf68de04ea5fc7a8fa0420e2e2864b501ab99c095f4a65b',
  ),
  (
    id: 'deep_forest_demon',
    slot: 'E',
    sha256: 'f34986a400420d98c00f189d32694f7b147c5ced051fdaea8b3c539de824ec31',
    originalSha256:
        'a0075530e2d249a1cbbbda38dd21efce4048b8fd40650e250a0d01a5b31d39c9',
  ),
  (
    id: 'restyle_sangue',
    slot: 'B',
    sha256: 'f79dd1e646502f1fa8d257a7588df45d231f2b28786992d5b526897499b3f0f2',
    originalSha256:
        'e8c2dda9da6c57d83378014899d4061fb0a9fc3da3fb39cb6488c1cf307260f2',
  ),
  (
    id: 'element_pack_cenere',
    slot: 'D',
    sha256: '55251b19bb6ab17e6bc2ca004a6f0eda778fd3f4e1683ed5bae8aa2572d1ba14',
    originalSha256:
        '3a0570cd83de73be6675e9e6ab1014650729931aa210494efa50f335ab343cb5',
  ),
  (
    id: 'element_pack_solare',
    slot: 'F',
    sha256: 'af2883a0b3cde42013a40be4af286fe932d60b20dce87d91f62c026788f1eb7b',
    originalSha256:
        'd87c7e232a1afa767a30c1c61713ae4b11753731cb93e9ae0ab09e2d2ea64387',
  ),
  (
    id: 'eclipse_bonfire',
    slot: 'F1',
    sha256: '306c4289327f13aec2503f4eb18cf7507f17627f843af5954a887157fd7ea3f1',
    originalSha256:
        '526ecfdf2c97ba2e560de911ae819fc86fde5df34c6b20607e0cee252c8f6bc4',
  ),
  (
    id: 'monster_lantern',
    slot: 'B1',
    sha256: '8a6a19c4a92f5c97d97dcfe9f195fea05c7d7e743817ce8c4794e025f2db9d02',
    originalSha256:
        'c45314c13881e7e6fdf798cb63bdb51d7fc9b9ff72f017fadc7741ec3d2ad330',
  ),
  (
    id: 'element_pack_gravita',
    slot: 'F',
    sha256: 'fa20910102366b71d8efa67fffad080f5819e08b967b679ae4665becd9b0a38f',
    originalSha256:
        'cf4263f3d13280db48f353dafbd900d80951d653b52a336880a6e8c6cdcef2ed',
  ),
  (
    id: 'ember_rite',
    slot: 'B',
    sha256: '8a098210e2600f0e29435810a65171683ba77d0b47fdb964600293d2958d1f6c',
    originalSha256:
        '466b24c6ca8b20cb8784858c01afd213ffabd96abb44790e15ab3ed734c7f888',
  ),
];

const _lot0605Votes = <_Vote>[
  (
    id: 'element_pack_nonmorto',
    slot: 'B',
    sha256: 'ca1a367bea72f38c8deef4c013e371518ad66e9e16ae833e9ff4c195bedb8e54',
    originalSha256:
        '3dbc5e0ac3faad59fbed171581a4a906805f83ae34df26beace4d925405e0d0d',
  ),
  (
    id: 'cathedral_rose',
    slot: 'C',
    sha256: 'dd6d45be133296d7674130b903edbd2690fd9fd0f3083f1797d0b3504cad2fbc',
    originalSha256:
        '93bce0ee97f01c05bb306c0ddc62c63770ecb055a7be0678e56288c9cae22dbd',
  ),
  (
    id: 'buried_herbarium',
    slot: 'C',
    sha256: '99e23d27b798fa13e3ee775a4a67a661487c32cdc72ac6bb62c8f37159bfe4b8',
    originalSha256:
        'acd686f09aca92bda9f53a9c1a2895bd21b419fb09bb54848eee1546b423254e',
  ),
  (
    id: 'element_pack_acqua',
    slot: 'E',
    sha256: '254e5233da7f33d7167b044c7e046200fa2abf7586ee741c22971c76b9a28a83',
    originalSha256:
        '65ad37f2316ef4c82a8852abca0c1783774cdf08343a6b596fae3e39aed0f856',
  ),
  (
    id: 'slime_prince',
    slot: 'C',
    sha256: '78673aa38a508986badb1a557c4deff9128561a5be408382dc72d2fee14b3c3c',
    originalSha256:
        '0b4d93e664bf8e121086cd10b781f6d958b667e8d03a368393e5c002acdade73',
  ),
  (
    id: 'element_pack_perforante',
    slot: 'C',
    sha256: '0a0a315fd09bbfffa6065c89eda20c11bd71032f3ec808a50fc1b3b813261535',
    originalSha256:
        'acfbfcd3b6840f5e8cd22b77967be495a1d002a29a10d906e82025234e6139cc',
  ),
  (
    id: 'plane_postea',
    slot: 'C1',
    sha256: '86264e7e129efbbabaad77cf7fce62bc3c5b77c9a72a268f650645ea5ef79ed2',
    originalSha256:
        '06fb00e289f2486085cbd10562604a09ade10de7beb3202e5965d2e40ea48bc5',
  ),
  (
    id: 'element_pack_benedizione',
    slot: 'C',
    sha256: 'a9b469418484a05881cd60983dfa5815c57585693743eaff64d1f16d4b4f2fda',
    originalSha256:
        '2db6d9b390ec2f9d4b90e104d4006b9bccd158a3d93d341c330ad16230d73ee1',
  ),
  (
    id: 'restyle_natura',
    slot: 'C1',
    sha256: '4e4bba45783efc5e1edfcc48a81d515ae8582aef43c37ba1eabfce23be790a7d',
    originalSha256:
        '7ce0ec3d8931ffd68744106e4989f62c4bc0d63233398619f57f726a495837da',
  ),
];

const _lot2101Votes = <_Vote>[
  (
    id: 'element_pack_vento',
    slot: 'B',
    sha256: 'b7e1fd833bdb397c673d6b5838d57bc23778faa3d966787801f10edfd9928f72',
    originalSha256:
        'b6138a3495942967a707ff4df7eb65d8c1fe8e64d6df5d3eace40bcf655917c3',
  ),
  (
    id: 'vtt_obsidian_grid',
    slot: 'F',
    sha256: '77bc6eda37e2476d9f215602e428284993e5e9e7b089321a4a4d68142b3d4cf3',
    originalSha256:
        '23dfc2154b38d91da11ca5a0bbe52b06b8de8184b33260e81169b93f15947a6f',
  ),
  (
    id: 'tidal_stained_glass',
    slot: 'C',
    sha256: '6189d08daebd70d3e724b5c768dcd79b83fac50f3f38c78aeaccc8c63c121335',
    originalSha256:
        'e59aaa0b9edd80e616e16bf44bced52fcf07654a0f4e57bc01cf49285040d9fe',
  ),
  (
    id: 'shadow_gate_rank',
    slot: 'B',
    sha256: '35118eacc20df438f63983e3f6e5be5303a8d39ddc69c33e37d68cfa3c5890ad',
    originalSha256:
        'f81562c21560f3ad50bd0560ef7675c8906222375cc5907ca567de79ecca3664',
  ),
  (
    id: 'plane_sacro',
    slot: 'F',
    sha256: '63b1e5984f0934f61f75ae49f81e9daa1a09523e82ea263585b2eb54e9bb955b',
    originalSha256:
        '073416aaa565b4a376b796600fd3902bf47e6f0ab531833f770b5273c29560a6',
  ),
  (
    id: 'element_pack_fulmine',
    slot: 'B',
    sha256: '27f3488297db8449af008429f41160e886543e7f8a26e841ff6d9c08a2cce441',
    originalSha256:
        '459a16335bad05959fefa68fddd08ddf4c915451518ee644818ea02dd3b25b18',
  ),
  (
    id: 'restyle_originale',
    slot: 'C',
    sha256: '58672010b725c89de5f7a424526c58311d510ec998bbb42d935b7e6f86ffd38e',
    originalSha256:
        'cdb7e5108ea1bd6f1ba08ea8f85bdaa751ce7e6a2b6d0133cdbec1ec7daf6d6c',
  ),
  (
    id: 'restyle_legno',
    slot: 'F',
    sha256: 'de4e35fef0ab8b99399ccae75171e9ba8239a03b36ddce9997d0d7032288efd7',
    originalSha256:
        '2b8a32a4fef36b975c8569be63b9e57b59a759d8ec91322e9ff262e0d3fd42e6',
  ),
  (
    id: 'element_pack_magia',
    slot: 'E',
    sha256: '8e52093ebbf793d76d3ab955874b78e00fd42752750a1f308991ab10ca5d2c6e',
    originalSha256:
        'bbcb06e21c6c81214787f0f7fdcd116b7ef8752b1262812fb86e1ad70d70b1ef',
  ),
];

const _lot1903Votes =
    <({String id, String slot, String sha256, String originalSha256})>[
      (
        id: 'ash_oracle',
        slot: 'E',
        sha256:
            '026cd05e896b92af1dc8f58cfa1e8659fee0e48b1987b4a1b617d6e802d9ad6f',
        originalSha256:
            '052b81c92b5321442cd85d0e5ebbceac359b9cb7f00cab7d8797cd29e07b5a31',
      ),
      (
        id: 'hidenas',
        slot: 'B',
        sha256:
            'ba6f9672b904b27dc70d4023a6c394e50800fee2d128488fa78295b4479219b3',
        originalSha256:
            'c5dabdc89a06516a3e9dd6be46b8d98b56df3a2a4bd8361d8b3d804bad24a899',
      ),
      (
        id: 'element_pack_sacro',
        slot: 'E',
        sha256:
            'c270a3d3be19296527b7a52e6f08d2af4451aeb053ec2dde1418cdf145b18484',
        originalSha256:
            'd3395d5b65d84bfe9794184726b8f7533db1b66dce1286199fb8f77494ad567c',
      ),
      (
        id: 'modern_school_day',
        slot: 'E',
        sha256:
            'de621adc0c1aff241abbe2d6ed21d06bf3021e76f614d5c5f272932ecf0de79a',
        originalSha256:
            '049e43ae77cf0ad81e15cee37eba6f60470bc1d8332f6e0760d7489423025729',
      ),
      (
        id: 'element_pack_corrotto',
        slot: 'F',
        sha256:
            '0abdea1a74fda8e69f4f7fabbcc9e575e0e306ac022335c784b347dd5d9a2b64',
        originalSha256:
            '05ab3e056c539a5eb2278ef7739b0f1e4a54fadf4e4730a95ac35f10f365087d',
      ),
      (
        id: 'canva_physical',
        slot: 'B',
        sha256:
            '0eff23044912ec3952296b489db9a24ed9fbf2eaf44de11863c355118d686ad4',
        originalSha256:
            '6f306865799476ec43b15a716280456292b6b0087321039e851d85a4e243381a',
      ),
      (
        id: 'witch_glass',
        slot: 'C',
        sha256:
            'c006b5dcfb163587f47cc6cc5f98e323e7c833f07adecb80e73dc02180fe4cf4',
        originalSha256:
            '2efd1120c81ea621cf9ac859483c4e8fbbd068f3c76dbfdc6b9c046b4a0e69c9',
      ),
      (
        id: 'element_pack_metallo',
        slot: 'E',
        sha256:
            '0a025e78d1d04c33003974fa1f86ca9764a21d8609d3a1fd0195f3b2f33de91e',
        originalSha256:
            '9f6e1ea2f0d5950e21507ae933300ef535def3590b273dd0dea94581429bfc23',
      ),
      (
        id: 'element_pack_cura',
        slot: 'C',
        sha256:
            'a3f28901ec8e8077f9d5aad75d0c1b94c0826a4f267631c6a86ce241e4bbcaf6',
        originalSha256:
            '96df6a3ee53145a1899c25ce484c07798d6befefc194e40323c688eca0003954',
      ),
      (
        id: 'plane_sotterraneo',
        slot: 'F',
        sha256:
            '980a106c5a53b9a99b12c83bd4958e06eaea76cd01e93bedc69659ff083dc54d',
        originalSha256:
            '87761fe64aa43b573e7ba683da01d8e0c7dfc9f529ea60728c6f088fb16fe7c9',
      ),
    ];

const _reliquaryHomeChoice = 'anime_reliquary';
const _reliquaryId = 'home_anime_reliquary';
const _reliquaryHomeAsset =
    'assets/oculum/theme_stories/webp/home_anime_reliquary_canon_20261128_c_e1393101.webp';
const _reliquaryPreviousAsset =
    'assets/oculum/theme_stories/webp/home_anime_reliquary.webp';

void main() {
  final laterChoices = [
    for (final name in [
      'approved-relics-20261129-0812',
      'approved-relics-20261129-1617',
      'approved-delegated-art-20261130',
      'approved-phone-20261210',
    ])
      ...((jsonDecode(File('docs/theme-art/$name.json').readAsStringSync())
              as Map<String, dynamic>)['choices']
          as List),
  ];
  String latestRelic(String id) =>
      laterChoices
          .where((c) => c['catalogueId'] == id && c['surface'] == 'relic')
          .map((c) => c['runtimeWebP'] as String)
          .firstOrNull ??
      'assets/themes/$id/overlays/relic.png';
  String? latestPhone(String id) =>
      laterChoices
          .where((c) => c['catalogueId'] == id && c['surface'] == 'phone')
          .map((c) => c['runtimeWebP'] as String)
          .firstOrNull ??
      (id == 'element_pack_angelico' ? _angelicoPhone : null);
  TestWidgetsFlutterBinding.ensureInitialized();

  final november29Choices =
      (jsonDecode(
                File(
                  'docs/theme-art/approved-art-20261129-0101.json',
                ).readAsStringSync(),
              )['choices']
              as List)
          .cast<Map<String, dynamic>>();

  final december10DesktopChoices =
      (jsonDecode(
                File(
                  'docs/theme-art/approved-desktop-20261210-b.json',
                ).readAsStringSync(),
              )['choices']
              as List)
          .cast<Map<String, dynamic>>();

  test('The canon contains exactly the approved desktop IDs', () {
    expect(december10DesktopChoices.map((choice) => choice['catalogueId']), [
      'element_pack_caos',
      'storm_cathedral',
    ]);
    expect(
      oculumApprovedThemeStoryAssets.keys,
      unorderedEquals([
        ..._votes.map((vote) => vote.id),
        ..._november28Votes.map((vote) => vote.id),
        ..._lot0605Votes.map((vote) => vote.id),
        ..._lot2101Votes.map((vote) => vote.id),
        ..._lot1903Votes.map((vote) => vote.id),
        ...november29Choices
            .where((choice) => choice['surface'] == 'desktop')
            .map((choice) => choice['catalogueId']),
        ...december10DesktopChoices.map((choice) => choice['catalogueId']),
        'kingi_wrong_future',
        'element_pack_oculum',
      ]),
    );
    expect(oculumApprovedThemeStoryAsset('whispering_reliquary'), isNull);
    expect(oculumApprovedThemeStoryAsset('element_pack_laser'), isNull);
    expect(oculumApprovedThemeStoryAsset('senka_kamaria'), isNull);
    for (final choice in december10DesktopChoices) {
      final id = choice['catalogueId'] as String;
      expect(choice['surface'], 'desktop', reason: id);
      expect(choice['slot'], 'B', reason: id);
      expect(
        oculumApprovedThemeStoryAsset(id),
        choice['runtimeWebP'],
        reason: id,
      );
      expect(oculumThemeAssetPacks[id]!.storyScene, choice['runtimeWebP']);
    }
  });

  test(
    'The 29 November theme scenes and relics load the voted files',
    () async {
      expect(november29Choices, hasLength(10));
      for (final choice in november29Choices) {
        final pack = oculumThemeAssetPacks[choice['catalogueId']]!;
        final path = choice['surface'] == 'desktop'
            ? pack.storyScene
            : pack.relic;
        expect(path, choice['runtimeWebP'], reason: pack.id);
        await _expectDigest(path, choice['sha256'] as String);
      }
    },
  );

  test('The 28 November choices load in their existing theme packs', () async {
    for (final vote in [
      ..._november28Votes,
      ..._lot0605Votes,
      ..._lot2101Votes,
      ..._lot1903Votes,
    ]) {
      final path =
          'assets/oculum/theme_stories/webp/${vote.id}_canon_20261128_'
          '${vote.slot.toLowerCase()}_${vote.sha256.substring(0, 8)}.webp';
      expect(oculumThemeAssetPacks[vote.id]?.storyScene, path, reason: vote.id);
      await _expectDigest(path, vote.sha256);
      await _expectDigest(
        'assets/oculum/theme_stories/webp/${vote.id}.webp',
        vote.originalSha256,
      );
    }
  });

  test('The 2101 desktop votes preserve phone and relic settings', () {
    for (final vote in _lot2101Votes) {
      final pack = oculumThemeAssetPacks[vote.id]!;
      expect(pack.id, vote.id);
      expect(pack.storySceneMobileAsset, latestPhone(vote.id), reason: vote.id);
      expect(pack.relic, latestRelic(vote.id));
    }
  });

  test('The 2101 Reliquiario vote only updates the Home choice', () {
    expect(oculumHomeArtworkChoices, contains(_reliquaryHomeChoice));
    expect(oculumHomeArtworkPath(_reliquaryHomeChoice), _reliquaryHomeAsset);
    expect(oculumHomeArtworkPath(_reliquaryId), _reliquaryHomeAsset);
    expect(oculumApprovedThemeStoryAsset(_reliquaryId), isNull);
    expect(oculumThemeAssetPacks.containsKey(_reliquaryId), isFalse);
    expect(
      oculumApprovedThemePhoneStoryAssets.containsKey(_reliquaryId),
      isFalse,
    );
    for (final id in [
      'restyle_originale',
      'restyle_legno',
      'element_pack_magia',
    ]) {
      expect(oculumApprovedHomeStoryAsset(id), isNull, reason: id);
    }
  });

  test('The 2101 Reliquiario asset matches the approved slot C', () async {
    await _expectDigest(
      _reliquaryHomeAsset,
      'e1393101350e7f222ce30682ce79ddbe43db4d453069233f1cd8ccf675b7788f',
    );
    await _expectDigest(
      _reliquaryPreviousAsset,
      '910fa4a1ffeb64088f690f620f02a35c34f6c0b83d76aaa434951a35749ff2ac',
    );
  });

  test(
    'Iride cesellata loads the approved C scene and keeps the original',
    () async {
      const id = 'element_pack_oculum';
      const chosen =
          'assets/oculum/theme_stories/webp/element_pack_oculum_canon_20261119_c_1455481c.webp';
      expect(oculumThemeAssetPacks[id]!.storyScene, chosen);
      await _expectDigest(
        chosen,
        '1455481c4b6e76d9c1ff154933fb0b21928ae5e69623463a66e187c49d46dcd9',
      );
      await _expectDigest(
        'assets/oculum/theme_stories/webp/$id.webp',
        '75862848778cf7ccade907103fc47668bf99fcde3834f4964234e461f10008c9',
      );
    },
  );

  test('Kingi shows the approved F scene and preserves its original', () async {
    const id = 'kingi_wrong_future';
    const chosen =
        'assets/oculum/theme_stories/webp/kingi_wrong_future_canon_20261119_f_cd1a4468.webp';
    final pack = oculumThemeAssetPacks[id]!;
    expect(pack.storyScene, chosen);
    expect(pack.relic, latestRelic(id));
    await _expectDigest(
      chosen,
      'cd1a44685152467a7f6d03a7f88741005b90211fd8e592f84f554c21243f53b1',
    );
    await _expectDigest(
      'assets/oculum/theme_stories/webp/$id.webp',
      'c640019286f53b80d8b671b4cd87bf6a716fd3555533ba2fa1a0b7123a51f3e8',
    );
  });

  testWidgets(
    'The thirty bundled canons match the user SHA and keep originals',
    (tester) async {
      for (final vote in _votes) {
        final asset = _votedPath(vote);
        expect(oculumApprovedThemeStoryAsset(vote.id), asset, reason: vote.id);
        await _expectDigest(asset, vote.sha256);
        await _expectDigest(
          'assets/oculum/theme_stories/webp/${vote.id}.webp',
          vote.originalSha256,
        );
      }
    },
  );

  test(
    'Existing pack IDs resolve the new scene without changing other surfaces',
    () {
      for (final vote in _votes) {
        if (vote.id.startsWith('home_')) {
          expect(oculumThemeAssetPacks.containsKey(vote.id), isFalse);
          continue;
        }
        final pack = oculumThemeAssetPacks[vote.id];
        expect(pack, isNotNull, reason: vote.id);
        expect(pack!.id, vote.id);
        expect(pack.storyScene, _votedPath(vote), reason: vote.id);
        // Later independent phone/relic selections do not alter desktop votes.
        expect(
          pack.storySceneMobileAsset,
          latestPhone(vote.id),
          reason: vote.id,
        );
        expect(pack.relic, latestRelic(vote.id));
      }
    },
  );

  testWidgets('Angelico switches from desktop D to phone F in portrait', (
    tester,
  ) async {
    const sheetId = 'angelico-portrait-vote';
    const id = 'element_pack_angelico';
    final pack = oculumThemeAssetPacks[id]!;
    final previous = oculumSheetRelicSelections.value;
    addTearDown(() => oculumSheetRelicSelections.value = previous);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    oculumSheetRelicSelections.value = {sheetId: id};
    tester.view.devicePixelRatio = 1;

    await _expectDigest(
      _angelicoPhone,
      'b17b8d788dcdcb445b6e0ef454345d088ea65c14cfa45909ae5f850352f810fc',
    );
    final app = MaterialApp(
      theme: ThemeData.dark().copyWith(
        extensions: const [
          OculumGothOrnaments(
            family: OculumGothFamily.crystal,
            ink: Colors.white,
            accent: Colors.blueGrey,
            opacity: .3,
            themeId: 'classic_reliquary',
          ),
        ],
      ),
      home: const OculumNarrativeBackground(sheetId: sheetId),
    );
    String scenePath() {
      final provider = tester.widget<Image>(find.byType(Image).first).image;
      final asset = provider is ResizeImage ? provider.imageProvider : provider;
      return (asset as AssetImage).assetName;
    }

    tester.view.physicalSize = const Size(1440, 1000);
    await tester.pumpWidget(app);
    expect(scenePath(), pack.storyScene);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pump();
    expect(scenePath(), _angelicoPhone);
    expect(pack.relic, latestRelic('element_pack_angelico'));
    expect(tester.takeException(), isNull);
  });

  test(
    'Explicit story, phone and relic overrides take precedence over stock art',
    () {
      const pack = OculumThemeAssetPack(
        'element_pack_angelico',
        'Custom title',
        'Custom motif',
        'Custom motion',
        framePackId: 'custom_frame',
        identityPrefix: 'custom_identity',
        storySceneAsset: 'assets/custom/story.webp',
        storySceneMobileAsset: 'assets/custom/phone.webp',
        relicAsset: 'assets/custom/relic.webp',
        maskedStorySceneAsset: 'assets/custom/masked.webp',
      );
      expect(pack.storyScene, 'assets/custom/story.webp');
      expect(pack.storySceneMobileAsset, 'assets/custom/phone.webp');
      expect(pack.relic, 'assets/custom/relic.webp');
      expect(pack.maskedStorySceneAsset, 'assets/custom/masked.webp');
      expect(
        pack.identityFrame,
        'assets/themes/custom_frame/frames/custom_identity-normal.png',
      );
    },
  );

  test(
    'Only voted manual Home aliases change and saved choice IDs remain valid',
    () {
      for (final (alias, id) in const [
        ('cathedral_eye', 'home_cathedral_eye'),
        ('canva_spirit_duelist', 'home_canva_spirit_duelist'),
        ('benedict', 'benedict'),
      ]) {
        expect(oculumHomeArtworkChoices, contains(alias));
        expect(oculumHomeArtworkPath(alias), oculumApprovedThemeStoryAsset(id));
        expect(oculumHomeArtworkPath(id), oculumApprovedThemeStoryAsset(id));
      }
      expect(oculumApprovedHomeStoryAsset('blood_court'), isNull);
      expect(
        oculumHomeArtworkPath('amber_shore'),
        'assets/oculum/home_art/amber_shore.png',
      );
      expect(
        oculumHomeArtworkPath('solar_islands'),
        'assets/oculum/theme_stories/webp/home_solar_islands.webp',
      );
      expect(
        oculumHomeArtworkPath('carne_viva_soglia_della_sutura'),
        'assets/oculum/theme_stories/webp/carne_viva_soglia_della_sutura.webp',
      );
    },
  );

  testWidgets('Different login scenes and the approved Senka surfaces stay intact', (
    tester,
  ) async {
    for (final (asset, digest) in const [
      (
        'assets/oculum/home_art/cathedral_eye.png',
        '2d8bfbf0c64b7dd6283c5789433147031a36a5bc88ff51463748dd39fa8da887',
      ),
      (
        'assets/oculum/home_art/canva_spirit_duelist.png',
        '5cb272b4ba75c9c1ae9ca49bb5105782e938e91d02308d25d994ba6188806cb7',
      ),
      (
        'assets/oculum/home_art_authored/theme_senka_kamaria_canon_20261115.webp',
        '5a4da2f6010d7b19dceb982aec98b2c2b78f03d1b1c693eef8f4a967addb0aba',
      ),
      (
        'assets/oculum/home_art_authored/theme_senka_kamaria_mobile_canon_20261115.webp',
        '401b45f8e5eca48af4bc88d87f02803696e2ef81f6b39ab1d0ffd9ebbf966f74',
      ),
      (
        'assets/oculum/home_art_authored/relic_senka_kamaria_canon_20261115.webp',
        'b58f5995de82bb03c0f03537967e5805056904cc687362bb26824728d8dfb005',
      ),
    ]) {
      await _expectDigest(asset, digest);
    }
    final senka = oculumThemeAssetPacks['senka_kamaria']!;
    expect(
      senka.storyScene,
      'assets/oculum/home_art_authored/theme_senka_kamaria_canon_20261115.webp',
    );
    expect(
      senka.storySceneMobileAsset,
      'assets/oculum/home_art_authored/theme_senka_kamaria_mobile_canon_20261115.webp',
    );
    expect(
      senka.relic,
      'assets/oculum/home_art_authored/relic_senka_kamaria_canon_20261115.webp',
    );
  });

  test(
    'Loading saved global, per-sheet and custom artwork does not migrate them',
    () async {
      final beforePresentation = oculumThemePresentation.value;
      final beforeSelections = Map<String, String>.of(
        oculumSheetRelicSelections.value,
      );
      final beforeCustom = Map<String, dynamic>.of(oculumCustomArtwork.value);
      addTearDown(() {
        oculumThemePresentation.value = beforePresentation;
        oculumSheetRelicSelections.value = beforeSelections;
        oculumCustomArtwork.value = beforeCustom;
      });
      final custom = <String, dynamic>{
        'version': 1,
        'enabled': true,
        'layers': [
          {
            'image': base64Encode([1, 2, 3]),
            'x': .3,
            'y': .8,
            'size': .2,
            'opacity': .3,
            'rotation': .5,
          },
        ],
        'colors': {'volonta': 0xff123456},
      };
      final values = <String, Object>{
        'oculum.transparency20261026': true,
        'oculum.themeArtPack': 'element_pack_angelico',
        'oculum.sheetRelicSelections': jsonEncode({
          'sheet-a': 'abyssal_tide',
          'sheet-b': 'moon_iron',
          'legacy-sheet': 'unknown-custom-id',
        }),
        'oculum.customArtwork.v1': encodeOculumArtwork(custom),
        'oculum.surfaceTransparency': .31,
        'oculum.controlTransparency': .21,
        'unrelated.save.sentinel': 'keep-this-byte-for-byte',
      };
      SharedPreferences.setMockInitialValues(values);
      await loadOculumThemePresentation();
      expect(oculumThemePresentation.value.artPackId, 'element_pack_angelico');
      expect(
        oculumThemePresentationForSheet('sheet-a').artPackId,
        'abyssal_tide',
      );
      expect(oculumThemePresentationForSheet('sheet-b').artPackId, 'moon_iron');
      expect(
        oculumThemePresentationForSheet('legacy-sheet').artPackId,
        'unknown-custom-id',
      );
      expect(oculumCustomArtwork.value, custom);
      expect(oculumCustomStatColor('volonta'), const Color(0xff123456));
      for (final id in ['element_pack_angelico', 'abyssal_tide', 'moon_iron']) {
        expect(
          oculumThemeAssetPacks[id]!.storyScene,
          oculumApprovedThemeStoryAsset(id),
        );
      }
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), unorderedEquals(values.keys));
      for (final entry in values.entries) {
        expect(prefs.get(entry.key), entry.value, reason: entry.key);
      }
    },
  );

  testWidgets('the active Gambio sheet changes artwork across grades', (
    tester,
  ) async {
    final dynamic state = await fixtures.mountSheet(
      tester,
      const Size(1440, 1000),
    );
    final previous = oculumSheetRelicSelections.value;
    addTearDown(() => oculumSheetRelicSelections.value = previous);
    state.updateOculumHomeUi(() {
      state.modalitaDesktop = true;
      state.nuovoDesignOculum = 'cattedrale';
      state.temiOldSchool = false;
      state.paginaCorrente = 0;
    });
    await tester.pump();
    final layer = find.byType(OculumNarrativeBackground);
    final sheetId = tester.widget<OculumNarrativeBackground>(layer).sheetId;
    final gambio = oculumCreatureRecognitionTheme(
      monsterBookEntryById('orea_gambio')!,
    );
    oculumSheetRelicSelections.value = {sheetId: gambio.id};
    final gradeOneArt = gambio.illustration!;
    final gradeTwoArt = OculumMonsterTheme.desktopIllustrationForId(
      'orea_gambio',
      grade: 2,
    )!;
    final token = <String, dynamic>{
      'side': 'enemy',
      'name': 'Gambio',
      'monsterBookId': 'orea_gambio',
      'spriteAssetPath': gradeOneArt,
    };
    const customAsset = 'assets/oculum/custom-gambio.webp';
    final probe = OculumPerformanceProbe(state);
    probe.ensureEncounters();
    state.masterInitiativePublished = true;
    final List<Map<String, dynamic>> tokens = state.masterInitiativeTokens;
    tokens
      ..clear()
      ..addAll([
        {...token, 'id': 'gambio-grade-one', 'grade': 1},
        {...token, 'id': 'gambio-grade-two', 'grade': 2},
        {
          ...token,
          'id': 'gambio-legacy-one',
          'grade': 1,
          'spriteAssetPath':
              'assets/oculum/home_art_authored/theme_orea_gambio_canon_20261129_c_83871ed0.webp',
        },
        {
          ...token,
          'id': 'gambio-legacy-two',
          'grade': 2,
          'spriteAssetPath':
              'assets/oculum/home_art_authored/theme_orea_gambio_canon_20261129_c_83871ed0.webp',
        },
        {
          ...token,
          'id': 'gambio-legacy-public',
          'spriteAssetPath':
              'assets/oculum/home_art_authored/theme_orea_gambio_canon_20261129_c_83871ed0.webp',
        },
        {...token, 'id': 'gambio-public-h', 'spriteAssetPath': gradeTwoArt},
        {
          ...token,
          'id': 'gambio-indaco',
          'grade': 2,
          'spriteAssetPath':
              'assets/oculum/home_art_authored/theme_orea_gambio_canon_20261129_i_86fc6b7e.webp',
        },
        {
          ...token,
          'id': 'gambio-gelso',
          'grade': 1,
          'spriteAssetPath':
              'assets/oculum/home_art_authored/theme_orea_gambio_canon_20261129_j_3f4deb9d.webp',
        },
        {
          ...token,
          'id': 'gambio-custom',
          'grade': 2,
          'spriteAssetPath': customAsset,
        },
      ]);
    final publicTokens = (probe.initiativeSnapshot()['tokens'] as List)
        .cast<Map<String, dynamic>>();
    final expectedSprites = <String, String>{
      'gambio-grade-one': gradeOneArt,
      'gambio-grade-two': gradeTwoArt,
      'gambio-legacy-one': gradeOneArt,
      'gambio-legacy-two': gradeTwoArt,
      'gambio-legacy-public': gradeOneArt,
      'gambio-public-h': gradeTwoArt,
      'gambio-indaco':
          'assets/oculum/home_art_authored/theme_orea_gambio_canon_20261129_i_86fc6b7e.webp',
      'gambio-gelso':
          'assets/oculum/home_art_authored/theme_orea_gambio_canon_20261129_j_3f4deb9d.webp',
      'gambio-custom': customAsset,
    };
    expect(tokens, hasLength(expectedSprites.length));
    expect(<String, String>{
      for (final entry in tokens)
        entry['id'] as String: entry['spriteAssetPath'] as String,
    }, expectedSprites);
    // Enemy artwork and Grade remain subject to encounter visibility.
    expect(publicTokens, hasLength(9));
    expect(
      publicTokens.map((entry) => entry['spriteAssetPath']),
      everyElement(''),
    );
    expect(publicTokens.every((entry) => !entry.containsKey('grade')), isTrue);
    final TextEditingController grade = state.gradoController;
    for (final (value, suffix) in [
      ('1', 'c_render_f_a8598980.webp'),
      ('2', 'h_12051427.webp'),
      ('1', 'c_render_f_a8598980.webp'),
    ]) {
      grade.text = value;
      await tester.pump();
      expect(
        tester.widget<OculumNarrativeBackground>(layer).monsterGrade,
        int.parse(value),
      );
      final images = tester.widgetList<Image>(
        find.descendant(of: layer, matching: find.byType(Image)),
      );
      final providers = images
          .map((image) => image.image)
          .map(
            (provider) =>
                provider is ResizeImage ? provider.imageProvider : provider,
          );
      expect(
        providers.whereType<AssetImage>().map((provider) => provider.assetName),
        anyElement(endsWith(suffix)),
      );
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('Voted Home artwork remains selectable through the real menu', (
    tester,
  ) async {
    final dynamic state = await fixtures.mountSheet(
      tester,
      const Size(1440, 1000),
    );
    final probe = OculumPerformanceProbe(state);
    state.updateOculumHomeUi(() {
      state.paginaCorrente = 17;
      state.homeArtworkChoice = 'amber_shore';
      state.homeArtworkFollowsTheme = false;
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final choice = find.byKey(
      const ValueKey('choose_home_artwork_cathedral_eye'),
    );
    expect(choice, findsOneWidget);
    await tester.ensureVisible(choice);
    await tester.tap(choice);
    await tester.pump();
    expect(state.homeArtworkChoice, 'cathedral_eye');
    expect(probe.snapshot()['homeArtworkChoice'], 'cathedral_eye');
    expect(probe.snapshot()['homeArtworkFollowsTheme'], isFalse);
    expect(
      probe.homeHeroArtwork(),
      oculumApprovedThemeStoryAsset('home_cathedral_eye'),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('The 2101 Reliquiario Home alias reloads in a new app state', (
    tester,
  ) async {
    final dynamic state = await fixtures.mountSheet(
      tester,
      const Size(1440, 1000),
    );
    state.updateOculumHomeUi(() {
      state.paginaCorrente = 17;
      state.homeArtworkChoice = 'amber_shore';
      state.homeArtworkFollowsTheme = false;
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final choice = find.byKey(
      const ValueKey('choose_home_artwork_$_reliquaryHomeChoice'),
    );
    expect(choice, findsOneWidget);
    await tester.ensureVisible(choice);
    await tester.tap(choice);
    await tester.pump();
    expect(state.homeArtworkChoice, _reliquaryHomeChoice);
    final saved = jsonEncode(OculumPerformanceProbe(state).snapshot());
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    final dynamic restarted = await fixtures.mountSheet(
      tester,
      const Size(1440, 1000),
    );
    expect(identical(restarted, state), isFalse);
    final probe = OculumPerformanceProbe(restarted);
    expect(probe.snapshot()['homeArtworkChoice'], isNot(_reliquaryHomeChoice));
    probe.load(jsonDecode(saved) as Map<String, dynamic>);
    await tester.pump();
    expect(probe.snapshot()['homeArtworkChoice'], _reliquaryHomeChoice);
    expect(probe.snapshot()['homeArtworkFollowsTheme'], isFalse);
    expect(probe.homeHeroArtwork(), _reliquaryHomeAsset);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });
}
