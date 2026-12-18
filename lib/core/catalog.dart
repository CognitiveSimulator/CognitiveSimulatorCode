import 'models.dart';

const List<DimensionSpec> kDimensions = [
  DimensionSpec(id: 'speed', name: 'SPEED', shortName: 'SPD'),
  DimensionSpec(id: 'precision', name: 'PRECISION', shortName: 'PRC'),
  DimensionSpec(id: 'memory', name: 'MEMORY', shortName: 'MEM'),
  DimensionSpec(id: 'attention', name: 'ATTENTION', shortName: 'ATT'),
  DimensionSpec(id: 'perception', name: 'PERCEPTION', shortName: 'PER'),
  DimensionSpec(id: 'spatial', name: 'SPATIAL', shortName: 'SPT'),
];

const List<TestSpec> kAllTests = [
  // ================= 11 ASSESSMENTS =================
  TestSpec(
    id: 'reaction',
    name: 'Reaction Time',
    category: TestCategory.core,
    dimId: 'speed',
    iconKey: 'bolt',
    desc: 'Tap the moment the pad turns green.',
    modes: [
      ModeSpec(
        id: 'single',
        label: 'One Round',
        desc: 'Single reaction check.',
        cfg: {'rounds': 1},
      ),
      ModeSpec(
        id: 'five',
        label: 'Five Rounds',
        desc: 'Average of five valid taps.',
        cfg: {'rounds': 5},
      ),
    ],
    fields: [
      FieldSpec(key: 'avg', label: 'Average RT', unit: 'ms', decimals: 0),
      FieldSpec(key: 'best', label: 'Fastest', unit: 'ms', decimals: 0),
      FieldSpec(key: 'slowest', label: 'Slowest', unit: 'ms'),
    ],
    primaryKey: 'avg',
    primaryHigher: false,
    cap: 600,
    capHigher: false,
    note:
        'Tap or press Space when the pad turns green. Early taps and timeouts are discarded.',
  ),
  TestSpec(
    id: 'aim',
    name: 'Aim Trainer',
    category: TestCategory.core,
    dimId: 'precision',
    iconKey: 'target',
    desc: 'Hit targets quickly with minimal misses.',
    modes: [
      ModeSpec(
        id: 'targets',
        label: '30 Targets',
        desc: 'Clear 30 stationary targets.',
        cfg: {'kind': 'targets', 'count': 30},
      ),
      ModeSpec(
        id: 'timed',
        label: '30 Seconds',
        desc: 'Hit each target before its ring runs out.',
        cfg: {'kind': 'timed', 'sec': 30},
      ),
      ModeSpec(
        id: 'moving',
        label: 'Moving 30s',
        desc: 'Keep hitting one moving target for 30 seconds.',
        cfg: {'kind': 'moving', 'sec': 30},
      ),
    ],
    fields: [
      FieldSpec(key: 'accuracy', label: 'Accuracy', unit: '%', decimals: 0),
      FieldSpec(key: 'hits', label: 'Hits', unit: '', decimals: 0),
      FieldSpec(key: 'avgMs', label: 'Avg per hit', unit: 'ms', decimals: 0),
    ],
    primaryKey: 'accuracy',
    primaryHigher: true,
    cap: 100,
    capHigher: true,
    note:
        'Clear 30 targets for time. Timed modes rank hits after a full 30 seconds. Three misses end the run.',
  ),
  TestSpec(
    id: 'sequence',
    name: 'Sequence Memory',
    category: TestCategory.core,
    dimId: 'memory',
    iconKey: 'grid',
    desc: 'Repeat the lit tiles in order or in reverse.',
    modes: [
      ModeSpec(
        id: 'classic',
        label: 'Classic',
        desc: 'Repeat the sequence in the same order.',
        cfg: {'reverse': false},
      ),
      ModeSpec(
        id: 'reverse',
        label: 'Reverse',
        desc: 'Repeat the sequence backwards.',
        cfg: {'reverse': true},
      ),
    ],
    fields: [
      FieldSpec(key: 'level', label: 'Highest level', unit: '', decimals: 0),
    ],
    primaryKey: 'level',
    primaryHigher: true,
    cap: 12,
    capHigher: true,
    note: 'One wrong tap ends the run.',
  ),
  TestSpec(
    id: 'number',
    name: 'Number Memory',
    category: TestCategory.core,
    dimId: 'memory',
    iconKey: 'hash',
    desc: 'Hold a flashing number in working memory.',
    modes: [
      ModeSpec(
        id: 'classic',
        label: 'Classic',
        desc: 'Type the full number in order.',
        cfg: {'reverse': false, 'step': false},
      ),
      ModeSpec(
        id: 'reverse',
        label: 'Reverse',
        desc: 'Type the digits backwards.',
        cfg: {'reverse': true, 'step': false},
      ),
      ModeSpec(
        id: 'step',
        label: 'Step Display',
        desc: 'Digits appear one at a time.',
        cfg: {'reverse': false, 'step': true},
      ),
    ],
    fields: [
      FieldSpec(key: 'digits', label: 'Digits', unit: '', decimals: 0),
    ],
    primaryKey: 'digits',
    primaryHigher: true,
    cap: 15,
    capHigher: true,
    note: 'Longer strings stay visible for longer.',
  ),
  TestSpec(
    id: 'tracking',
    name: 'Object Tracking',
    category: TestCategory.core,
    dimId: 'attention',
    iconKey: 'orbit',
    desc: 'Keep your eyes on the marked dots while they move.',
    modes: [
      ModeSpec(
        id: 'classic',
        label: 'Classic',
        desc: 'Targets stay the same colour.',
        cfg: {'distraction': false},
      ),
      ModeSpec(
        id: 'distraction',
        label: 'Distraction',
        desc: 'Dots briefly change colour mid-flight.',
        cfg: {'distraction': true},
      ),
    ],
    fields: [
      FieldSpec(
        key: 'rounds',
        label: 'Rounds passed',
        unit: '/16',
        decimals: 0,
      ),
    ],
    primaryKey: 'rounds',
    primaryHigher: true,
    cap: 16,
    capHigher: true,
    note: 'Select the original targets after the dots stop.',
  ),
  TestSpec(
    id: 'stroop',
    name: 'Stroop Test',
    category: TestCategory.core,
    dimId: 'attention',
    iconKey: 'stroop',
    desc: 'Follow the rule to choose the ink or word.',
    modes: [
      ModeSpec(
        id: 'classic',
        label: 'Classic',
        desc: '24 items, always name the ink colour.',
        cfg: {'switch': false},
      ),
      ModeSpec(
        id: 'switch',
        label: 'Switch',
        desc: 'Rule changes between Word and Colour.',
        cfg: {'switch': true},
      ),
    ],
    fields: [
      FieldSpec(key: 'accuracy', label: 'Accuracy', unit: '%', decimals: 0),
      FieldSpec(
        key: 'avgRt',
        label: 'Avg correct RT',
        unit: 'ms',
        decimals: 0,
      ),
    ],
    primaryKey: 'accuracy',
    primaryHigher: true,
    cap: 100,
    capHigher: true,
    note: '24 items per run. Only correct answers enter average RT.',
  ),
  TestSpec(
    id: 'time',
    name: 'Time Perception',
    category: TestCategory.core,
    dimId: 'perception',
    iconKey: 'clock',
    desc: 'Judge duration without a visible counter.',
    modes: [
      ModeSpec(
        id: 'target',
        label: 'Target Time',
        desc: 'Stop at the target second.',
        cfg: {'kind': 'target'},
      ),
      ModeSpec(
        id: 'reproduce',
        label: 'Reproduce',
        desc: 'Watch a duration, then repeat it.',
        cfg: {'kind': 'reproduce'},
      ),
      ModeSpec(
        id: 'compare',
        label: 'Compare',
        desc: 'Choose which of two durations was longer.',
        cfg: {'kind': 'compare'},
      ),
    ],
    fields: [
      FieldSpec(key: 'score', label: 'Timing score', unit: '', decimals: 0),
      FieldSpec(key: 'err', label: 'Mean error', unit: '%', decimals: 1),
    ],
    primaryKey: 'score',
    primaryHigher: true,
    cap: 100,
    capHigher: true,
    note:
        'Compare scores use accuracy. Other modes subtract the mean percentage error from 100.',
  ),
  TestSpec(
    id: 'rotation',
    name: 'Mental Rotation',
    category: TestCategory.core,
    dimId: 'spatial',
    iconKey: 'cube',
    desc: 'Find the same object seen from another angle.',
    modes: [
      ModeSpec(
        id: 'match',
        label: 'Match',
        desc: 'Pick the matching shape from four options.',
        cfg: {'kind': 'match'},
      ),
      ModeSpec(
        id: 'judge',
        label: 'Judge',
        desc: 'Decide whether two shapes are the same.',
        cfg: {'kind': 'judge'},
      ),
    ],
    fields: [
      FieldSpec(key: 'accuracy', label: 'Accuracy', unit: '%', decimals: 0),
      FieldSpec(key: 'avgRt', label: 'Avg RT', unit: 'ms', decimals: 0),
    ],
    primaryKey: 'accuracy',
    primaryHigher: true,
    cap: 100,
    capHigher: true,
    note:
        'Drag to rotate the reference by a quarter turn. All 12 answers count towards your time.',
  ),
  TestSpec(
    id: 'color',
    name: 'Colour Discs',
    category: TestCategory.core,
    dimId: 'perception',
    iconKey: 'eye',
    desc: 'Read the figure hidden in coloured dots.',
    modes: [
      ModeSpec(
        id: 'direction',
        label: 'Gap Direction',
        desc: 'Find the opening in the ring.',
        cfg: {'kind': 'direction'},
      ),
      ModeSpec(
        id: 'number',
        label: 'Number',
        desc: 'Read the digit inside the disc.',
        cfg: {'kind': 'number'},
      ),
      ModeSpec(
        id: 'animal',
        label: 'Animal',
        desc: 'Identify the animal silhouette.',
        cfg: {'kind': 'animal'},
      ),
    ],
    fields: [
      FieldSpec(key: 'accuracy', label: 'Accuracy', unit: '%', decimals: 0),
      FieldSpec(key: 'correct', label: 'Correct', unit: '/20', decimals: 0),
    ],
    primaryKey: 'accuracy',
    primaryHigher: true,
    cap: 100,
    capHigher: true,
    note:
        '20 untimed items. This is a colour-discrimination exercise, not a medical diagnosis.',
  ),
  TestSpec(
    id: 'schulte',
    name: 'Schulte Table',
    category: TestCategory.core,
    dimId: 'precision',
    iconKey: 'scan',
    desc: 'Tap numbers in order as fast as you can.',
    modes: [
      ModeSpec(
          id: 'g4',
          label: '4 × 4',
          desc: '16 cells, good for a phone.',
          cfg: {'n': 4}),
      ModeSpec(
          id: 'g5',
          label: '5 × 5',
          desc: '25 cells, standard table.',
          cfg: {'n': 5}),
      ModeSpec(
          id: 'g6',
          label: '6 × 6',
          desc: '36 cells, denser scan.',
          cfg: {'n': 6}),
      ModeSpec(
          id: 'g7',
          label: '7 × 7',
          desc: '49 cells, high load.',
          cfg: {'n': 7}),
      ModeSpec(
          id: 'g8',
          label: '8 × 8',
          desc: '64 cells, high load.',
          cfg: {'n': 8}),
      ModeSpec(
          id: 'g9',
          label: '9 × 9',
          desc: '81 cells, best on a large display.',
          cfg: {'n': 9}),
      ModeSpec(
          id: 'g10',
          label: '10 × 10',
          desc: '100 cells, maximum load.',
          cfg: {'n': 10}),
    ],
    fields: [
      FieldSpec(key: 'sec', label: 'Time', unit: 's', decimals: 1),
      FieldSpec(key: 'errors', label: 'Mis-taps', unit: '', decimals: 0),
    ],
    primaryKey: 'perCell',
    primaryHigher: false,
    cap: 1.2,
    capHigher: false,
    note:
        'Choose the order and colours before the clock starts. Your profile uses time per cell.',
  ),
  TestSpec(
    id: 'cps',
    name: 'CPS Click Speed',
    category: TestCategory.core,
    dimId: 'speed',
    iconKey: 'sped',
    desc: 'Tap as fast as you can for a fixed duration.',
    modes: [
      ModeSpec(id: 's1', label: '1 s', desc: 'Quick burst.', cfg: {'sec': 1}),
      ModeSpec(
          id: 'sprint',
          label: '5 s sprint',
          desc: 'Reach 30 taps in five seconds.',
          cfg: {'sec': 5}),
      ModeSpec(
          id: 'steady',
          label: '10 s rhythm',
          desc: 'Hit 9 taps in each two-second window.',
          cfg: {'sec': 10}),
      ModeSpec(
          id: 's5', label: '5 s', desc: 'Daily practice.', cfg: {'sec': 5}),
      ModeSpec(
          id: 's10', label: '10 s', desc: 'Steady pace.', cfg: {'sec': 10}),
      ModeSpec(id: 's20', label: '20 s', desc: 'Endurance.', cfg: {'sec': 20}),
      ModeSpec(id: 's30', label: '30 s', desc: 'Long run.', cfg: {'sec': 30}),
      ModeSpec(id: 's40', label: '40 s', desc: 'Focus run.', cfg: {'sec': 40}),
      ModeSpec(
          id: 's50', label: '50 s', desc: 'Max duration.', cfg: {'sec': 50}),
    ],
    fields: [
      FieldSpec(key: 'cps', label: 'CPS', unit: '', decimals: 2),
      FieldSpec(key: 'clicks', label: 'Clicks', unit: '', decimals: 0),
    ],
    primaryKey: 'cps',
    primaryHigher: true,
    cap: 12,
    capHigher: true,
    note:
        'The first tap starts the clock. Press Space or tap the target to score.',
  ),

  // ================= 5 SKILL GAMES =================
  TestSpec(
    id: 'counter',
    name: 'Tap Counter',
    category: TestCategory.skill,
    dimId: null,
    iconKey: 'tap',
    desc: 'Tap the pad or press Space. Holds count once.',
    modes: [
      ModeSpec(id: 's5', label: '5 s', desc: 'Short burst.', cfg: {'sec': 5}),
      ModeSpec(id: 's10', label: '10 s', desc: 'Standard.', cfg: {'sec': 10}),
      ModeSpec(id: 's20', label: '20 s', desc: 'Rhythm.', cfg: {'sec': 20}),
      ModeSpec(id: 's30', label: '30 s', desc: 'Endurance.', cfg: {'sec': 30}),
      ModeSpec(
          id: 's60', label: '60 s', desc: 'Max endurance.', cfg: {'sec': 60}),
    ],
    fields: [
      FieldSpec(key: 'sps', label: 'Taps / s', unit: '', decimals: 2),
      FieldSpec(key: 'taps', label: 'Taps', unit: '', decimals: 0),
    ],
    primaryKey: 'sps',
    primaryHigher: true,
    cap: 12,
    capHigher: true,
    note:
        'Star tiers by taps per second: <2 / 2–3.9 / 4–5.9 / 6–7.9 / 8–9.9 / 10+.',
  ),
  TestSpec(
    id: 'clicker',
    name: 'Tap Clicker',
    category: TestCategory.skill,
    dimId: null,
    iconKey: 'hash',
    desc: 'Earn points, hire assistants, grow output.',
    modes: [
      ModeSpec(
        id: 'endless',
        label: 'Endless Run',
        desc: 'No timer. Save your best rate.',
        cfg: {},
      ),
    ],
    fields: [
      FieldSpec(key: 'pps', label: 'Best PPS', unit: '', decimals: 1),
      FieldSpec(key: 'points', label: 'Total points', unit: '', decimals: 0),
    ],
    primaryKey: 'pps',
    primaryHigher: true,
    cap: 100,
    capHigher: true,
    note:
        'Tap or press Space to earn points. Offline output runs at 25% for up to eight hours.',
  ),
  TestSpec(
    id: 'keyboard',
    name: 'Key Check',
    category: TestCategory.skill,
    dimId: null,
    iconKey: 'key',
    desc: 'Practise 36 keys by touch or keyboard.',
    modes: [
      ModeSpec(
        id: 'guided',
        label: 'Guided 30',
        desc: 'Tap the highlighted key 30 times.',
        cfg: {'n': 30, 'guided': true},
      ),
      ModeSpec(
        id: 'free',
        label: 'Free Explore',
        desc: 'Light up every key in any order.',
        cfg: {'n': 36, 'guided': false},
      ),
    ],
    fields: [
      FieldSpec(key: 'accuracy', label: 'Accuracy', unit: '%', decimals: 0),
      FieldSpec(key: 'avgRt', label: 'Avg RT', unit: 'ms', decimals: 0),
    ],
    primaryKey: 'accuracy',
    primaryHigher: true,
    cap: 100,
    capHigher: true,
    note:
        'Use the on-screen keys or your keyboard. Free Explore counts each letter and digit once.',
  ),
  TestSpec(
    id: 'coreball',
    name: 'Coreball',
    category: TestCategory.skill,
    dimId: null,
    iconKey: 'pin',
    desc: 'Shoot balls into the gaps of a spinning core.',
    modes: [
      ModeSpec(
        id: 'levels',
        label: 'Levels 1–80',
        desc:
            'Unlock levels in order. Adjust spin speed and watch for reversals.',
        cfg: {},
      ),
    ],
    fields: [
      FieldSpec(key: 'level', label: 'Level cleared', unit: '', decimals: 0),
      FieldSpec(key: 'shots', label: 'Shots fired', unit: '', decimals: 0),
    ],
    primaryKey: 'level',
    primaryHigher: true,
    cap: 80,
    capHigher: true,
    note:
        'Only the tips collide. Tap or press Space to launch. Adjust the speed with the slider.',
  ),
  TestSpec(
    id: 'dino',
    name: 'Dino Run',
    category: TestCategory.skill,
    dimId: null,
    iconKey: 'dino',
    desc: 'Jump cactus, duck under flyers, survive the speed-up.',
    modes: [
      ModeSpec(
        id: 'classic',
        label: 'Classic Run',
        desc: 'Tap to start. Jump, duck or drop quickly in midair.',
        cfg: {},
      ),
    ],
    fields: [
      FieldSpec(key: 'score', label: 'Score', unit: '', decimals: 0),
    ],
    primaryKey: 'score',
    primaryHigher: true,
    cap: 3000,
    capHigher: true,
    note:
        'Tap or press Space to run and jump. Hold Duck or ↓ to crouch or descend quickly.',
  ),
];

final Map<String, TestSpec> kTestMap = {
  for (final t in kAllTests) t.id: t,
};

final List<TestSpec> kCoreTests =
    kAllTests.where((t) => t.category == TestCategory.core).toList();

final List<TestSpec> kSkillTests =
    kAllTests.where((t) => t.category == TestCategory.skill).toList();
