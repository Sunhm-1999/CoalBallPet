import 'care_models.dart';

/// 护理笔记「步骤卡」的两块补充内容（2026-11-19 护理笔记改版）：
///
/// 1. **每一步的数字阈值 / 易错点**——步骤卡底部那条 ⚠ 警示；
/// 2. **这一项大概要花多久**——首屏 meta 行的「约 5 分钟」。
///
/// ## 为什么不塞进 `CareKnowledge`
///
/// `care_knowledge.dart` 的正文是**编辑内容**，按「7 个护理项 × 犬猫 × 中英」四张表
/// 维护、共 28 条。给每一步再加一个字段，等于四张表 28 条要一起改，而且步骤卡与正文
/// 会绑死。这里按「护理项 + 物种」给出与 `CareKnowledge.steps` **下标对齐**的警示句，
/// 正文表一行不动，改版只落在这一个文件里。
///
/// ## 硬约束
///
/// 返回列表的**长度不保证**等于 `steps.length`：页面按 `index < list.length` 取，
/// 取不到就不显示警示条，绝不越界。**改 `steps` 的顺序时必须同步这里**，否则警示会
/// 挂到别的步骤上——这是这份文件唯一的维护风险，故写在这里而不是藏在实现里。
///
/// ## 文案口径
///
/// 警示句只写**可执行的数字阈值**（1 毫米 / 37℃ / 30 分钟 / 8–12 小时），不写
/// 「注意安全」「如有不适请咨询兽医」这类无信息量的话——那些话在免责声明里已经说过
/// 一次，重复只会让警示条变成噪音。
List<String?> careStepWarnings(
  CareCategory category, {
  required bool english,
  required bool isCat,
}) {
  final base = _baseOf(category);
  if (english) {
    return switch (base) {
      CareCategory.all => const <String?>[],
      CareCategory.bath =>
        isCat
            ? const <String?>[
                null,
                'Water at about 38°C — keep it off the eyes and ears.',
                'Use a quiet dryer and go section by section. Never aim at the face.',
              ]
            : const <String?>[
                null,
                'Water at about 37°C — test with your elbow, keep it under 40°C.',
                'Armpits, belly and between the toes must be bone dry, or it smells again tomorrow.',
              ],
      CareCategory.nails =>
        isCat
            ? const <String?>[
                'Trim 1–2 mm at a time and stop at the pink.',
                'Two or three nails per sitting, then a treat.',
                null,
              ]
            : const <String?>[
                'Dark nails: 1 mm at a time, stop the moment you see a dark dot.',
                'Three seconds of grinding is enough — never grind into the pink.',
                null,
              ],
      // 猫的耳朵 / 牙是另一套步骤（猫版第 1 步就把「滴液 + 揉耳根」并在一起，
      // 牙则是先用指套适应），警示句必须跟着步骤走，不能照抄犬版。
      CareCategory.ears =>
        isCat
            ? const <String?>[
                'No alcohol or peroxide; massage the base for 10 seconds.',
                'Wipe the outer ear only — never push a bud in.',
                'Folded ears have narrow canals: discharge means a vet visit.',
              ]
            : const <String?>[
                'No alcohol or hydrogen peroxide — they make it worse.',
                'Massage the base for 10 seconds; you should hear the liquid.',
                'A cotton bud only cleans the outer ear. Never push it in.',
              ],
      CareCategory.dental =>
        isCat
            ? const <String?>[
                'Finger brush for 2–3 days before a real brush.',
                'Pet toothpaste only — human toothpaste is toxic.',
                'Start with 5 seconds, work up to 30 within a week.',
              ]
            : const <String?>[
                'Pet toothpaste only — human toothpaste is toxic to them.',
                null,
                'Start with 5 seconds, work up to 30 seconds within a week.',
              ],
      CareCategory.deworm => const <String?>[
        'Dose by weight — 1 kg off can mean an overdose.',
        'Outdoor: monthly. Internal: every 3 months.',
        null,
        'Check behind the ears, armpits and between the toes for ticks.',
      ],
      CareCategory.checkup => const <String?>[
        'Fast for 8–12 hours; water is fine.',
        null,
        'Add imaging from age 7 up.',
      ],
      CareCategory.vaccine => const <String?>[
        'Fever, diarrhoea or lethargy — rebook, do not vaccinate.',
        'Wait 30 minutes at the clinic; swelling or vomiting means get the vet now.',
        'No bath and no rough play for a week.',
        null,
      ],
    };
  }
  return switch (base) {
    CareCategory.all => const <String?>[],
    CareCategory.bath =>
      isCat
          ? const <String?>[null, '水温 38℃ 左右，避开眼睛和耳朵。', '低噪吹水机，分区吹，别对着脸。']
          : const <String?>[
              null,
              '水温 37℃ 左右，手肘试温，别超过 40℃。',
              '腋下、肚皮、脚缝没吹干，第二天就返味。',
            ],
    CareCategory.nails =>
      isCat
          ? const <String?>['只剪尖端 1–2 毫米，看到粉色就停。', '一次剪两三根就停，剪完给零食。', null]
          : const <String?>['深色指甲一次只剪 1 毫米，看到黑点就停。', '磨 3 秒就够，别磨到粉色。', null],
    // 猫的耳朵 / 牙是另一套步骤（猫版第 1 步就把「滴液 + 揉耳根」并在一起，
    // 牙则是先用指套适应），警示句必须跟着步骤走，不能照抄犬版。
    CareCategory.ears =>
      isCat
          ? const <String?>[
              '别用酒精、双氧水；揉耳根 10 秒。',
              '甩完只擦外耳，棉签别往里捅。',
              '折耳猫耳道窄，分泌物多就去看医生。',
            ]
          : const <String?>[
              '别用酒精、双氧水，越擦越刺激。',
              '揉 10 秒，听到水声就对了。',
              '棉签只擦外耳，别往里捅。',
            ],
    CareCategory.dental =>
      isCat
          ? const <String?>[
              '先戴指套 2–3 天，再换牙刷。',
              '只用宠物牙膏，人用牙膏会中毒。',
              '先刷 5 秒就停，一周内加到 30 秒。',
            ]
          : const <String?>['只用宠物牙膏，人用牙膏会中毒。', null, '先刷 5 秒就停，一周内加到 30 秒。'],
    CareCategory.deworm => const <String?>[
      '按体重选药，差 1 公斤都可能超量。',
      '体外每月 1 次，体内每 3 个月 1 次。',
      null,
      '耳后、腋下、趾缝重点摸蜱虫。',
    ],
    CareCategory.checkup => const <String?>[
      '空腹 8–12 小时，水照常喝。',
      null,
      '7 岁以上加做影像。',
    ],
    CareCategory.vaccine => const <String?>[
      '发热、腹泻、精神差就改约。',
      '留观 30 分钟；脸肿、呕吐立刻找医生。',
      '一周内别洗澡、别剧烈运动。',
      null,
    ],
  };
}

/// 这一项**大概要花多久**：首屏 meta 行的第三段（`约 5 分钟`）。
///
/// 只给「在家做」的护理项报时长；体检 / 疫苗是到院流程，报的是到院当天的总耗时，
/// 文案上仍写「约」，因为它含排队与留观，不是一个能掐准的数。
String? careDurationLabel(
  CareCategory category, {
  required bool english,
  required bool isCat,
}) {
  final base = _baseOf(category);
  final minutes = switch (base) {
    CareCategory.all || CareCategory.bath => isCat ? 35 : 25,
    CareCategory.nails => 5,
    CareCategory.ears => 3,
    CareCategory.dental => 2,
    CareCategory.deworm => 2,
    CareCategory.checkup => 60,
    CareCategory.vaccine => 40,
  };
  if (english) {
    return minutes >= 60 ? 'about 1 hr' : 'about $minutes min';
  }
  return minutes >= 60 ? '约 1 小时' : '约 $minutes 分钟';
}

/// `all` 在护理笔记里不会出现（列表固定 7 项），真走到这里按洗澡处理，
/// 与 `careKindOf` / `careKnowledgeOf` 的兜底口径一致。
CareCategory _baseOf(CareCategory category) =>
    category == CareCategory.all ? CareCategory.bath : category;
