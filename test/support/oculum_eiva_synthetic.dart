import '../oculum_combat_turn_status_regression_test.dart'
    as combat_turn_status_regression;
import '../oculum_threshold_attack_test.dart' as threshold_attack;
import '../oculum_skill_effect_legacy_id_test.dart' as skill_effect_legacy_id;
import '../oculum_skill_catalogue_isolation_test.dart'
    as skill_catalogue_isolation;
import '../oculum_role_return_test.dart' as role_return;
import '../oculum_pvp_fight_end_test.dart' as pvp_fight_end;
import '../oculum_fortune_combat_commit_test.dart' as fortune_combat_commit;
import '../oculum_eiva_target_test.dart' as eiva_target;
import '../oculum_theme_button_frame_test.dart' as theme_button_frame;
import '../oculum_guest_defense_reaction_test.dart' as guest_defense_reaction;
import '../oculum_first_kill_reward_test.dart' as first_kill_reward;
import '../oculum_first_kill_ledger_test.dart' as first_kill_ledger;
import '../oculum_first_kill_plan_test.dart' as first_kill_plan;
import '../oculum_eiva_role_panel_test.dart' as eiva_role_panel;
import '../oculum_fight_effective_shield_test.dart' as fight_effective_shield;
import '../oculum_first_kill_owner_test.dart' as first_kill_owner;
import '../oculum_first_kill_master_test.dart' as first_kill_master;
import '../oculum_combat_browser_test.dart' as combat_browser;
import '../oculum_title_open_actions_test.dart' as title_open_actions;
import '../oculum_escape_response_regression_test.dart'
    as escape_response_regression;
import '../oculum_escape_fight_end_test.dart' as escape_fight_end;
import '../oculum_vitalium_test.dart' as vitalium;
import '../oculum_quick_dispatch_test.dart' as dispatch;
import '../oculum_personal_palette_privacy_test.dart' as palette;
import '../oculum_quick_turn_test.dart' as quick;
import '../oculum_eiva_review_test.dart' as review;
import '../oculum_fight_creator_privacy_test.dart' as private_fight;
import '../oculum_fight_creator_test.dart' as creator;
import '../oculum_compact_controls_test.dart' as compact;
import '../oculum_orea_neutral_generation_test.dart' as orea;
import '../oculum_online_stale_support_test.dart' as online_stale_support;
import '../oculum_online_fight_restart_test.dart' as online_fight_restart;
import '../oculum_oculum_shield_break_test.dart' as oculum_shield_break;
import '../oculum_normal_shield_break_test.dart' as normal_shield_break;
import '../oculum_online_damage_layers_test.dart' as online_damage_layers;
// Opt in only. Empty images and a local substitute font test actions and permissions.
import '../oculum_dice_no_underlines_test.dart' as t6;
import '../oculum_current_screen_dice_test.dart' as t5;
import '../oculum_shared_encounter_selection_test.dart' as t4;
import '../oculum_master_participant_menu_test.dart' as t3;
import '../oculum_encounter_stage_test.dart' as t2;
import '../oculum_encounter_visibility_test.dart' as t1;
import '../oculum_fight_teams_test.dart' as t0;
import '../oculum_eiva_integration_test.dart' as eiva;
import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bytes = ByteData.sublistView(
    img.encodePng(img.Image(width: 32, height: 32)),
  );
  final manifest = ByteData.sublistView(
    File('build/unit_test_assets/AssetManifest.bin').readAsBytesSync(),
  );
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', (ByteData? message) async {
          final name = utf8.decode(
            message!.buffer.asUint8List(
              message.offsetInBytes,
              message.lengthInBytes,
            ),
          );
          if (name.endsWith('.ttf')) {
            return ByteData.sublistView(
              File(
                Platform.environment['OCULUM_MATRIX_FONT'] ??
                    '/usr/share/fonts/truetype/open-sans/OpenSans-Regular.ttf',
              ).readAsBytesSync(),
            );
          }
          if (name == "AssetManifest.bin") return manifest;
          if (name.startsWith('assets/') &&
              (name.endsWith('.png') ||
                  name.endsWith('.webp') ||
                  name.endsWith('.jpg'))) {
            return bytes;
          }
          return null;
        });
  });
  group("creator", creator.main);
  group("compact", compact.main);
  group("orea", orea.main);
  group("draft_privacy", private_fight.main);
  group("fight_teams", t0.main);
  group("encounter_visibility", t1.main);
  group("encounter_stage", t2.main);
  group("master_participant_menu", t3.main);
  group("shared_encounter_selection", t4.main);
  group("current_screen_dice", t5.main);
  group("dice_no_underlines", t6.main);
  group("Eiva", eiva.main);
  group("quick", quick.main);
  group("dispatch", dispatch.main);
  group("palette", palette.main);
  group("eiva_review", review.main);
  group('online_damage_layers', online_damage_layers.main);
  group('normal_shield_break', normal_shield_break.main);
  group('oculum_shield_break', oculum_shield_break.main);
  group('online_fight_restart', online_fight_restart.main);
  group('online_stale_support', online_stale_support.main);
  group('vitalium', vitalium.main);
  group('escape_fight_end', escape_fight_end.main);
  group('escape_response_regression', escape_response_regression.main);
  group('title_open_actions', title_open_actions.main);
  group('combat_browser', combat_browser.main);
  group('first_kill_master', first_kill_master.main);
  group('first_kill_owner', first_kill_owner.main);
  group('fight_effective_shield', fight_effective_shield.main);
  group('eiva_role_panel', eiva_role_panel.main);
  group('first_kill_plan', first_kill_plan.main);
  group('first_kill_ledger', first_kill_ledger.main);
  group('first_kill_reward', first_kill_reward.main);
  group('guest_defense_reaction', guest_defense_reaction.main);
  group('theme_button_frame', theme_button_frame.main);
  group('eiva_target', eiva_target.main);
  group('fortune_combat_commit', fortune_combat_commit.main);
  group('pvp_fight_end', pvp_fight_end.main);
  group('role_return', role_return.main);
  group('skill_catalogue_isolation', skill_catalogue_isolation.main);
  group('skill_effect_legacy_id', skill_effect_legacy_id.main);
  group('threshold_attack', threshold_attack.main);
  group('combat_turn_status_regression', combat_turn_status_regression.main);
}
