import 'package:flutter/widgets.dart';

import '../core/runtime_guard.dart';
import 'assessments/aim_trainer_game.dart';
import 'assessments/colour_discs_game.dart';
import 'assessments/cps_click_game.dart';
import 'assessments/mental_rotation_game.dart';
import 'assessments/number_memory_game.dart';
import 'assessments/object_tracking_game.dart';
import 'assessments/reaction_time_game.dart';
import 'assessments/schulte_table_game.dart';
import 'assessments/sequence_memory_game.dart';
import 'assessments/stroop_test_game.dart';
import 'assessments/time_perception_game.dart';
import 'skills/coreball_game.dart';
import 'skills/dino_run_game.dart';
import 'skills/key_check_game.dart';
import 'skills/tap_clicker_game.dart';
import 'skills/tap_counter_game.dart';

Widget buildGameWidget(GameRuntime rt, Key runKey) {
  switch (rt.test.id) {
    case 'reaction':
      return ReactionTimeGame(key: runKey, rt: rt);
    case 'aim':
      return AimTrainerGame(key: runKey, rt: rt);
    case 'sequence':
      return SequenceMemoryGame(key: runKey, rt: rt);
    case 'number':
      return NumberMemoryGame(key: runKey, rt: rt);
    case 'tracking':
      return ObjectTrackingGame(key: runKey, rt: rt);
    case 'stroop':
      return StroopTestGame(key: runKey, rt: rt);
    case 'time':
      return TimePerceptionGame(key: runKey, rt: rt);
    case 'rotation':
      return MentalRotationGame(key: runKey, rt: rt);
    case 'color':
      return ColourDiscsGame(key: runKey, rt: rt);
    case 'schulte':
      return SchulteTableGame(key: runKey, rt: rt);
    case 'cps':
      return CpsClickGame(key: runKey, rt: rt);
    case 'counter':
      return TapCounterGame(key: runKey, rt: rt);
    case 'clicker':
      return TapClickerGame(key: runKey, rt: rt);
    case 'keyboard':
      return KeyCheckGame(key: runKey, rt: rt);
    case 'coreball':
      return CoreballGame(key: runKey, rt: rt);
    case 'dino':
      return DinoRunGame(key: runKey, rt: rt);
    default:
      return const Center(child: Text('Test unavailable'));
  }
}
