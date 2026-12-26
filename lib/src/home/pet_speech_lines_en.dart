/// 台词池的**英文版**：与 `pet_speech_lines.dart` 里那 22 个中文池一一对应。
///
/// ## 为什么英文单独一个文件
///
/// 中文池是 `const` 表，被 `PetStageAction` 的 **const 构造点**直接引用
/// （`pet_idle_animations.dart` 里 `speechLines: huskyWalkSpeechLines`），
/// 不能改成带运行时语言参数的构造。所以英文只能是**同结构并列的第二份数据**，
/// 由 `pet_speech_lines.dart` 的 `localizedSpeechLines()` 按语言选表。
///
/// 把这些数据放进 `pet_speech_lines.dart`（861 行、中文已验收）会让两侧都难审、
/// 也容易在改动中文时误伤英文；独立成文件后**中文池逐字不动**，英文是纯新增。
///
/// ## 长度约束（改文案必须遵守）
///
/// 气泡底是九宫格图，文字**单行不换行**（`PetSpeechBubble` 的 `maxLines: 1`），
/// 过宽会被外层 `FittedBox(scaleDown)` 整体缩小——缩过头就看不清了。
/// 中文池按「≤19 字」定的尺寸口径（见 `pet_speech_lines.dart` 顶部说明），
/// 英文对齐为 **≤22 个字符**：拉丁字形约 0.5em 宽，22 字符的实际渲染宽度仍明显
/// 窄于 19 个汉字，所以既保证单行放得下、也不会触发额外的缩小。
///
/// ## 图标
///
/// 气泡按**句子文本**查图标（`speechLineIcon`），所以英文句子必须在
/// [huskySpeechLineIconsEn] / [genericSpeechLineIconsEn] 里登记，否则英文界面会
/// 丢掉气泡左侧那枚小图标（24 枚集合图，编号含义见 `pet_speech_lines.dart`）。
/// 登记时**沿用对应中文句子的同一枚图标**，保持「贴包袱不贴主题」的选法。
///
/// ## 维护口径
///
/// - 每个英文池的**条数与顺序必须与同名中文池一致**（同一动作、同一抽签池）；
/// - 文风照中文池的意图，不逐字直译：哈士奇池要「二哈」的欠揍感，
///   通用犬 / 通用猫池是正常的宠物第一人称碎碎念，猫池更高冷；
/// - 猫池**不配狗向图标**（狗爪 / 断绳 / 骨头 / 狗粮碗 / 狗屁股 / 三只狗头 / 消防栓），
///   与中文池同一约束；
/// - 句子文本在本文件内**全局唯一**：图标按文本查表，重复会让登记的图标互相覆盖；
/// - 缩写一律用全称（`I am` / `do not` / `cannot`），与工程既有英文文案（如
///   `home_messages.dart` 的宠物口吻）同一风格；全称比缩写多占 1–2 个字符，
///   所以每句都按 ≤22 硬卡一遍。
library;

// ---------- 哈士奇（8 个池） ----------

/// 走路时的台词池（对应 `huskyWalkSpeechLines`，16 条）。
const huskyWalkSpeechLinesEn = <String>[
  'Just out for a stroll',
  'Move it, on patrol',
  'Make way for the king',
  'Not a stroll, a check',
  'I run this street',
  'Move, I am on duty',
  'Swagger on point',
  'Do not ask. Patrol',
  'Strut like a legend',
  'My turf, my rules',
  'Cockier. Yes, cockier',
  'Coming through, move',
  'Road is too narrow',
  'Sausage spotted. Go',
  'Marking my empire',
  'Oops, tripped. Normal',
];

/// 跑路时的台词池（对应 `huskyRunSpeechLines`，14 条）。
const huskyRunSpeechLinesEn = <String>[
  'Let go and I am gone',
  'A dog made of wind',
  'Let go, I am flying',
  'This run is my life',
  'Catch me? Not today',
  'Freedom tastes dusty',
  'I do not run, I fly',
  'Say it: I am so fast',
  'Peak dog life. Now.',
  'I cannot catch myself',
  'Do not bother chasing',
  'Short legs, still fly',
  'Let go, I am a flash',
  'Cat ahead. Charge!',
];

/// 跳跃时的台词池（对应 `huskyJumpSpeechLines`，14 条）。
const huskyJumpSpeechLinesEn = <String>[
  'Watch. One demo only',
  'Three, two, one, up',
  'I am off to the sky',
  'Gravity is off today',
  'Jump as dog, land god',
  'This height is pro',
  'Mid-air twist, pro',
  'I am flying! Look!',
  'Blink and you miss it',
  'No ceiling, no floor',
  'How high? Up to luck',
  'Sofa started it',
  'Table in my way, jump',
  'Missed. Again. Shh',
];

/// 转身时的台词池（对应 `huskyTurnSpeechLines`，12 条）。
const huskyTurnSpeechLinesEn = <String>[
  'Hmph. Turning around',
  'Back view. Deadly',
  'No touching. I am mad',
  'My back says it all',
  'I turn. I am too cool',
  'No coaxing. Nope',
  'Who called? Stranger',
  'This is graceful no',
  'Pat me, get my butt',
  'Bath? Do not know it',
  'Spin off the dumb',
  'My neck is listening',
];

/// 休息时的台词池（对应 `huskySleepSpeechLines`，14 条）。
const huskySleepSpeechLinesEn = <String>[
  'Time to lie flat',
  'Quiet. I am slacking',
  'Tired. Dog life, meh',
  'Slacking feels great',
  'Mainly just comfy',
  'Not lazy, recharging',
  'Lying flat is a vibe',
  'Five min. Just five',
  'In dreams I am king',
  'Sleep, wake a hero',
  'This floor is mine',
  'Only wake me for meat',
  'Dream wolf, real slap',
  'Busy growing a brain',
];

/// 通用二哈语录（对应 `huskyGreetSpeechLines`，14 条）。
const huskyGreetSpeechLinesEn = <String>[
  'Hi, the sled squad',
  'Meet the derp dog',
  'Praise me. Urgent',
  'You really get me',
  'Feed me more. Now',
  'Even I do not get me',
  'Not dumb, just happy',
  'My life runs on looks',
  'Derp is pure joy',
  'I am a joy fountain',
  'Derp yes, ugly no',
  'My brain is bad WiFi',
  'No asking. Dog ideas',
  'The voices are back',
];

/// 握手时的台词池（对应 `huskyShakeHandsSpeechLines`，14 条）。
const huskyShakeHandsSpeechLinesEn = <String>[
  'Paw for treat. Deal?',
  'Kind to me? Jerky',
  'Friends, then the paw',
  'This paw is VIP',
  'Meaty hand? Fine',
  'Done shaking. Treat?',
  'Nice deal. Pay up',
  'Manners, not begging',
  'Too tight. I shed',
  'First paw loan ever',
  'Paw is out. You know',
  'Nice to meet. Paw',
  'Shake ok, rub = extra',
  'Treat after the shake',
];

/// 摸头时的台词池（对应 `huskyPatHeadSpeechLines`，14 条）。
const huskyPatHeadSpeechLinesEn = <String>[
  'Head rubs feel great',
  'One treat per rub',
  'Do not stop. So good',
  'Keep going, then nap',
  'My head is addictive',
  'My head is prime land',
  'No stopping. Not done',
  'Your hand beats jerky',
  'Rubs make me smart',
  'Free rubs. You win',
  'Fine, I cannot hide',
  'Worth one whole treat',
  'Borrowing your hand',
  'Enough. I wreck now',
];

// ---------- 通用犬（7 个池） ----------

/// 对应 `genericDogWalkLeftSpeechLines`（12 条）。
const genericDogWalkLeftSpeechLinesEn = <String>[
  'That tree needs me',
  'Outside: sniff first',
  'Not slow, road smells',
  'This road is all news',
  'Move, walking myself',
  'A walk, not wandering',
  'Moving my old bones',
  'This smell. Something',
  'Do not rush. Sniffing',
  'Marked the whole way',
  'Follow me, stay found',
  'Tail wag, good day',
];

/// 对应 `genericDogRunLeftSpeechLines`（12 条）。
const genericDogRunLeftSpeechLinesEn = <String>[
  'Wind up, I go first',
  'Run fast, no worries',
  'Late, not running',
  'Short legs, no fear',
  'Meat ahead. Charging',
  'Nobody stops this run',
  'Full speed, zero plan',
  'Faster for the treats',
  'No chasing. You lose',
  'One lap, still me',
  'Flying ears, free me',
  'Four paws, stand back',
];

/// 对应 `genericDogJumpSpeechLines`（12 条）。
const genericDogJumpSpeechLinesEn = <String>[
  'Cannot reach? Jump',
  'Crouch before takeoff',
  'This height? Easy',
  'One two three, spring',
  'Up here, better view',
  'Just training my hops',
  'Land clean, look cool',
  'Sofa too low. Shelf',
  'Air time, joy time',
  'Missed. Jump again',
  'That jump was pro',
  'After this, dinner',
];

/// 对应 `genericDogTurnAroundSpeechLines`（12 条）。
const genericDogTurnAroundSpeechLinesEn = <String>[
  'Turn around, new mood',
  'No more pics. Turning',
  'No pets. Just my back',
  'Me? I heard nothing',
  'Spin to check behind',
  'I turn for elegance',
  'My back has stories',
  'Did not catch that',
  'Turned, still handsome',
  'My butt says a lot',
  'Turn, look out window',
  'I have my reasons',
];

/// 对应 `genericDogSleepSpeechLines`（12 条）。
const genericDogSleepSpeechLinesEn = <String>[
  'Done for today. Sleep',
  'Cold floor, so nice',
  'Lights off. Dreaming',
  'Just five more minutes',
  'Dreaming meat. Hush',
  'Down easy, up hard',
  'Asleep. Ask tomorrow',
  'This corner is mine',
  'Eyes closed, all quiet',
  'Sleep. Life is short',
  'Asleep, I know nobody',
  'Snore loud, dream well',
];

/// 对应 `genericDogIdleBSpeechLines`（12 条）。
const genericDogIdleBSpeechLinesEn = <String>[
  'Hot. Tongue out again',
  'My tail will not stop',
  'See you, I am happy',
  'Tongue out to be cute',
  'This weather is a lot',
  'Tail wags are free',
  'Happy, so I pant',
  'Long tongue, sorry',
  'Tail is a fan now',
  'All good. Just happy',
  'I am smiling, see?',
  'Two wags, then pet me',
];

/// 对应 `genericDogIdleCSpeechLines`（12 条）。
const genericDogIdleCSpeechLinesEn = <String>[
  'Left is quiet. Right?',
  'Who called? Looking',
  'Ears up, signal full',
  'Who is this paw for?',
  'A noise. Let me check',
  'Want a snack? Maybe',
  'Wait, is that meat?',
  'Ears up, brain later',
  'Looking all around',
  'Someone at the door?',
  'Paw up, saying hi',
  'Nothing. Just looking',
];

// ---------- 通用猫（7 个池） ----------

/// 对应 `genericCatWalkLeftSpeechLines`（12 条）。
const genericCatWalkLeftSpeechLinesEn = <String>[
  'Slow steps, good pose',
  'Inspecting my land',
  'Move, I am patrolling',
  'Been here. Noted',
  'Not a sign I like you',
  'Tail up, good mood',
  'Cold floor, claw time',
  'Strangers, same path',
  'Slow because I watch',
  'All this is my turf',
  'Silent steps. Pro',
  'Too close. Not yet',
];

/// 对应 `genericCatRunLeftSpeechLines`（12 条）。
const genericCatRunLeftSpeechLinesEn = <String>[
  'Me run? Give a reason',
  'None can catch me',
  'Snack noise, I appear',
  'This speed? Instinct',
  'Out of my way, dinner',
  'Door: 1 sec. Table: 2',
  'Running messes my fur',
  'Fast since I am light',
  'Why rush? I will run',
  'Call it Lightning Cat',
  'Not fear. Just bored',
  'My chasers are behind',
];

/// 对应 `genericCatJumpSpeechLines`（12 条）。
const genericCatJumpSpeechLinesEn = <String>[
  'Up top for the view',
  'This height? Cat easy',
  'The shelf is my land',
  'Crouch, store power',
  'Silent landing. Basic',
  'I land soft. Relax',
  'Floor crowded. Table',
  'One leap, still classy',
  'Watch my soft landing',
  'A jump for dried fish',
  'Nine lives, so I jump',
  'Missed? I let you win',
];

/// 对应 `genericCatTurnAroundSpeechLines`（12 条）。
const genericCatTurnAroundSpeechLinesEn = <String>[
  'No petting. Turning',
  'No photos right now',
  'Turning is a favor',
  'Did I call you? No',
  'Back view: my best',
  'Turned, still ignoring',
  'Did not hear a thing',
  'Cold is my talent',
  'One look and I lose',
  'Tail flick means no',
  'Watching the window',
  'Turning means no talk',
];

/// 对应 `genericCatSleepSpeechLines`（12 条）。
const genericCatSleepSpeechLinesEn = <String>[
  'Sleeping. Lights off',
  'This box is mine now',
  'Sleep is serious work',
  'Sleep is the cat law',
  'No touching. Charging',
  'Best nap: in the sun',
  'Asleep. No calling me',
  'Dreams full of fish',
  'Blanket cave is safe',
  'Loud purr, deep sleep',
  'Sixteen hours, normal',
  'Awake just to nap',
];

/// 对应 `genericCatGroomSpeechLines`（12 条）。
const genericCatGroomSpeechLinesEn = <String>[
  'Fur is messy. Fix it',
  'No dust on this cat',
  'Lick clean, look fine',
  'No guests. Grooming',
  'Dirty fur gets licked',
  'Grooming. Keep away',
  'Three paws to go',
  'Shake head, shinier',
  'This fur is my brand',
  'Touched me? Relick',
  'Clean cats own sofas',
  'Lick first, then sleep',
];

/// 对应 `genericCatIdleCSpeechLines`（12 条）。
const genericCatIdleCSpeechLinesEn = <String>[
  'Head tilt, play cute',
  'What are you up to?',
  'Ear turn. Message in',
  'Paw up, I have words',
  'A sound. Observing',
  'Is that for me? Maybe',
  'Paw up means I care',
  'Tilted head, no clue',
  'Eyes on you, paw up',
  'Hold still. Let me see',
  'Sounds like a tin can',
  'Nothing. Just cute',
];

// ---------- 图标与权重 ----------

/// 哈士奇英文台词的图标（下标 + 1），键是**英文句子**。
///
/// 与 `huskySpeechLineIcons` 同一张 24 枚集合图；每句沿用其对应中文句子的图标，
/// 顺序与 [huskyWalkSpeechLinesEn] 等池子逐条对齐（改池子顺序要同步改这里）。
const huskySpeechLineIconsEn = <String, int>{
  // walk_left
  'Just out for a stroll': 1,
  'Move it, on patrol': 3,
  'Make way for the king': 2,
  'Not a stroll, a check': 20,
  'I run this street': 22,
  'Move, I am on duty': 14,
  'Swagger on point': 23,
  'Do not ask. Patrol': 24,
  'Strut like a legend': 5,
  'My turf, my rules': 15,
  'Cockier. Yes, cockier': 7,
  'Coming through, move': 6,
  'Road is too narrow': 12,
  'Sausage spotted. Go': 4,
  'Marking my empire': 3,
  'Oops, tripped. Normal': 8,
  // run_left
  'Let go and I am gone': 8,
  'A dog made of wind': 9,
  'Let go, I am flying': 10,
  'This run is my life': 21,
  'Catch me? Not today': 22,
  'Freedom tastes dusty': 23,
  'I do not run, I fly': 11,
  'Say it: I am so fast': 1,
  'Peak dog life. Now.': 2,
  'I cannot catch myself': 9,
  'Do not bother chasing': 6,
  'Short legs, still fly': 5,
  'Let go, I am a flash': 11,
  'Cat ahead. Charge!': 24,
  // jump
  'Watch. One demo only': 22,
  'Three, two, one, up': 10,
  'I am off to the sky': 18,
  'Gravity is off today': 19,
  'Jump as dog, land god': 2,
  'This height is pro': 22,
  'Mid-air twist, pro': 9,
  'I am flying! Look!': 10,
  'Blink and you miss it': 1,
  'No ceiling, no floor': 16,
  'How high? Up to luck': 5,
  'Sofa started it': 13,
  'Table in my way, jump': 23,
  'Missed. Again. Shh': 7,
  // turn_around
  'Hmph. Turning around': 7,
  'Back view. Deadly': 6,
  'No touching. I am mad': 5,
  'My back says it all': 22,
  'I turn. I am too cool': 18,
  'No coaxing. Nope': 23,
  'Who called? Stranger': 20,
  'This is graceful no': 2,
  'Pat me, get my butt': 6,
  'Bath? Do not know it': 8,
  'Spin off the dumb': 9,
  'My neck is listening': 7,
  // sleep
  'Time to lie flat': 17,
  'Quiet. I am slacking': 18,
  'Tired. Dog life, meh': 7,
  'Slacking feels great': 23,
  'Mainly just comfy': 16,
  'Not lazy, recharging': 21,
  'Lying flat is a vibe': 13,
  'Five min. Just five': 17,
  'In dreams I am king': 2,
  'Sleep, wake a hero': 15,
  'This floor is mine': 1,
  'Only wake me for meat': 4,
  'Dream wolf, real slap': 24,
  'Busy growing a brain': 19,
  // greet
  'Hi, the sled squad': 24,
  'Meet the derp dog': 5,
  'Praise me. Urgent': 20,
  'You really get me': 21,
  'Feed me more. Now': 16,
  'Even I do not get me': 7,
  'Not dumb, just happy': 1,
  'My life runs on looks': 22,
  'Derp is pure joy': 23,
  'I am a joy fountain': 9,
  'Derp yes, ugly no': 22,
  'My brain is bad WiFi': 8,
  'No asking. Dog ideas': 19,
  'The voices are back': 20,
  // shake_hands
  'Paw for treat. Deal?': 1,
  'Kind to me? Jerky': 15,
  'Friends, then the paw': 24,
  'This paw is VIP': 2,
  'Meaty hand? Fine': 4,
  'Done shaking. Treat?': 16,
  'Nice deal. Pay up': 22,
  'Manners, not begging': 7,
  'Too tight. I shed': 23,
  'First paw loan ever': 8,
  'Paw is out. You know': 20,
  'Nice to meet. Paw': 5,
  'Shake ok, rub = extra': 12,
  'Treat after the shake': 21,
  // pat_head
  'Head rubs feel great': 21,
  'One treat per rub': 15,
  'Do not stop. So good': 17,
  'Keep going, then nap': 18,
  'My head is addictive': 19,
  'My head is prime land': 2,
  'No stopping. Not done': 1,
  'Your hand beats jerky': 4,
  'Rubs make me smart': 19,
  'Free rubs. You win': 22,
  'Fine, I cannot hide': 7,
  'Worth one whole treat': 15,
  'Borrowing your hand': 21,
  'Enough. I wreck now': 13,
};

/// 通用犬 / 通用猫英文台词的图标（下标 + 1），键是**英文句子**。
///
/// 与 `genericSpeechLineIcons` 同一张 24 枚集合图；每句沿用其对应中文句子的图标。
/// 猫那几池同样**不配狗向图标**（狗爪 / 断绳 / 骨头 / 狗粮碗 / 狗屁股 / 三只狗头 /
/// 消防栓），沿用中文表选出的那 15 枚。
const genericSpeechLineIconsEn = <String, int>{
  // 通用犬 · walk_left
  'That tree needs me': 20,
  'Outside: sniff first': 3,
  'Not slow, road smells': 4,
  'This road is all news': 1,
  'Move, walking myself': 22,
  'A walk, not wandering': 5,
  'Moving my old bones': 15,
  'This smell. Something': 23,
  'Do not rush. Sniffing': 7,
  'Marked the whole way': 3,
  'Follow me, stay found': 24,
  'Tail wag, good day': 9,
  // 通用犬 · run_left
  'Wind up, I go first': 9,
  'Run fast, no worries': 11,
  'Late, not running': 20,
  'Short legs, no fear': 22,
  'Meat ahead. Charging': 4,
  'Nobody stops this run': 8,
  'Full speed, zero plan': 10,
  'Faster for the treats': 16,
  'No chasing. You lose': 6,
  'One lap, still me': 24,
  'Flying ears, free me': 21,
  'Four paws, stand back': 14,
  // 通用犬 · jump
  'Cannot reach? Jump': 20,
  'Crouch before takeoff': 10,
  'This height? Easy': 2,
  'One two three, spring': 9,
  'Up here, better view': 18,
  'Just training my hops': 1,
  'Land clean, look cool': 22,
  'Sofa too low. Shelf': 13,
  'Air time, joy time': 21,
  'Missed. Jump again': 7,
  'That jump was pro': 15,
  'After this, dinner': 16,
  // 通用犬 · turn_around
  'Turn around, new mood': 9,
  'No more pics. Turning': 6,
  'No pets. Just my back': 22,
  'Me? I heard nothing': 20,
  'Spin to check behind': 19,
  'I turn for elegance': 2,
  'My back has stories': 21,
  'Did not catch that': 5,
  'Turned, still handsome': 22,
  'My butt says a lot': 6,
  'Turn, look out window': 18,
  'I have my reasons': 5,
  // 通用犬 · sleep
  'Done for today. Sleep': 17,
  'Cold floor, so nice': 21,
  'Lights off. Dreaming': 18,
  'Just five more minutes': 17,
  'Dreaming meat. Hush': 16,
  'Down easy, up hard': 13,
  'Asleep. Ask tomorrow': 20,
  'This corner is mine': 14,
  'Eyes closed, all quiet': 21,
  'Sleep. Life is short': 19,
  'Asleep, I know nobody': 5,
  'Snore loud, dream well': 18,
  // 通用犬 · idle_b（待机 B）
  'Hot. Tongue out again': 21,
  'My tail will not stop': 9,
  'See you, I am happy': 21,
  'Tongue out to be cute': 5,
  'This weather is a lot': 7,
  'Tail wags are free': 21,
  'Happy, so I pant': 19,
  'Long tongue, sorry': 5,
  'Tail is a fan now': 9,
  'All good. Just happy': 21,
  'I am smiling, see?': 7,
  'Two wags, then pet me': 1,
  // 通用犬 · idle_c（待机 C）
  'Left is quiet. Right?': 20,
  'Who called? Looking': 5,
  'Ears up, signal full': 11,
  'Who is this paw for?': 1,
  'A noise. Let me check': 20,
  'Want a snack? Maybe': 4,
  'Wait, is that meat?': 16,
  'Ears up, brain later': 19,
  'Looking all around': 7,
  'Someone at the door?': 5,
  'Paw up, saying hi': 1,
  'Nothing. Just looking': 22,
  // 通用猫 · walk_left
  'Slow steps, good pose': 2,
  'Inspecting my land': 22,
  'Move, I am patrolling': 12,
  'Been here. Noted': 20,
  'Not a sign I like you': 7,
  'Tail up, good mood': 21,
  'Cold floor, claw time': 12,
  'Strangers, same path': 22,
  'Slow because I watch': 19,
  'All this is my turf': 2,
  'Silent steps. Pro': 18,
  'Too close. Not yet': 20,
  // 通用猫 · run_left
  'Me run? Give a reason': 20,
  'None can catch me': 11,
  'Snack noise, I appear': 21,
  'This speed? Instinct': 9,
  'Out of my way, dinner': 21,
  'Door: 1 sec. Table: 2': 10,
  'Running messes my fur': 19,
  'Fast since I am light': 9,
  'Why rush? I will run': 7,
  'Call it Lightning Cat': 11,
  'Not fear. Just bored': 22,
  'My chasers are behind': 10,
  // 通用猫 · jump
  'Up top for the view': 18,
  'This height? Cat easy': 22,
  'The shelf is my land': 2,
  'Crouch, store power': 19,
  'Silent landing. Basic': 12,
  'I land soft. Relax': 21,
  'Floor crowded. Table': 13,
  'One leap, still classy': 2,
  'Watch my soft landing': 12,
  'A jump for dried fish': 20,
  'Nine lives, so I jump': 21,
  'Missed? I let you win': 7,
  // 通用猫 · turn_around
  'No petting. Turning': 12,
  'No photos right now': 22,
  'Turning is a favor': 2,
  'Did I call you? No': 20,
  'Back view: my best': 18,
  'Turned, still ignoring': 7,
  'Did not hear a thing': 19,
  'Cold is my talent': 22,
  'One look and I lose': 23,
  'Tail flick means no': 21,
  'Watching the window': 18,
  'Turning means no talk': 22,
  // 通用猫 · sleep
  'Sleeping. Lights off': 17,
  'This box is mine now': 14,
  'Sleep is serious work': 19,
  'Sleep is the cat law': 17,
  'No touching. Charging': 11,
  'Best nap: in the sun': 18,
  'Asleep. No calling me': 17,
  'Dreams full of fish': 21,
  'Blanket cave is safe': 13,
  'Loud purr, deep sleep': 9,
  'Sixteen hours, normal': 20,
  'Awake just to nap': 17,
  // 通用猫 · groom（待机 B）
  'Fur is messy. Fix it': 19,
  'No dust on this cat': 22,
  'Lick clean, look fine': 21,
  'No guests. Grooming': 12,
  'Dirty fur gets licked': 19,
  'Grooming. Keep away': 2,
  'Three paws to go': 7,
  'Shake head, shinier': 9,
  'This fur is my brand': 21,
  'Touched me? Relick': 12,
  'Clean cats own sofas': 13,
  'Lick first, then sleep': 18,
  // 通用猫 · idle_c（待机 C）
  'Head tilt, play cute': 21,
  'What are you up to?': 20,
  'Ear turn. Message in': 11,
  'Paw up, I have words': 12,
  'A sound. Observing': 20,
  'Is that for me? Maybe': 21,
  'Paw up means I care': 2,
  'Tilted head, no clue': 19,
  'Eyes on you, paw up': 23,
  'Hold still. Let me see': 22,
  'Sounds like a tin can': 21,
  'Nothing. Just cute': 23,
};

/// 英文台词里的**重点句权重**（对应 `huskySpeechLineWeights`）。
///
/// 中文那边「没事，我溜达。」是 3 倍权重（现网贴纸的原味经典），
/// 英文对应句同样给 3 倍，保证两个语言下这句话的出现频率一致。
const huskySpeechLineWeightsEn = <String, int>{'Just out for a stroll': 3};
