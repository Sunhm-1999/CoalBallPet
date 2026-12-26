/// 新手指南 · **犬版**内容（17 张卡：环境准备 4 / 科学饮食 4 / 行为管理 4 / 健康管理 5）。
///
/// 骨架与猫版**逐格同构**（同四章、同卡数），所以切换物种时列表总高基本不变，
/// 滚动位置可以保留。犬猫同一句话的卡从 `pet_guide_content_shared.dart` 引用，
/// 只写一次；带犬专属数字与动作的卡写在这里（`PetGuideScope.dogOnly`）。
library;

import '../theme/pet_tokens.dart';
import 'pet_guide_content_shared.dart';
import 'pet_guide_models.dart';

PetGuideVersion petGuideDogVersion() => PetGuideVersion(
  species: PetGuideSpecies.dog,
  coverAsset: PetAssets.petGuideCoverDog,
  sections: [
    PetGuideSection(
      id: PetGuideSectionId.environment,
      title: '环境准备',
      lead: '到家前 3 天，先把一个安全的家准备好',
      accent: PetGuideAccent.guide,
      cards: [
        petGuideCardHomeSafety,
        PetGuideCard(
          id: 'dog-space',
          scope: PetGuideScope.dogOnly,
          title: '专属空间与用品',
          conclusion: '航空箱是它的窝，不是关禁闭的地方。',
          points: [
            '笼门常年打开，里面铺它熟悉的垫子，让它自己进出。',
            '永远不要用笼子当惩罚——一旦变成"犯错的地方"，它就不肯进了。',
            '防滑食碗 + 一个单独的水碗，吃饭与喝水位置分开一点。',
            '幼犬期准备 2–3 个可啃咬的替代物，换着给，避免它去啃家具。',
          ],
          sources: [PetGuideSource.aaha, PetGuideSource.fearFree],
        ),
        PetGuideCard(
          id: 'dog-exercise',
          scope: PetGuideScope.dogOnly,
          title: '运动与作息',
          conclusion: '按品种与年龄定运动量，每天固定时间、固定路线。',
          points: [
            '参考量：小型犬 30–40 分钟 / 天，中型犬 60 分钟，工作犬与牧羊犬 90–120 分钟。',
            '幼犬按月龄递增：每月龄约 5 分钟 × 2 次，骨骼闭合前不做长距离奔跑与跳跃。',
            '固定时间、固定路线能让它更快建立排便规律。',
            '饭后 1 小时再剧烈运动，尤其大型犬（见健康管理章的胃扭转）。',
          ],
          sources: [PetGuideSource.aaha],
        ),
        PetGuideCard(
          id: 'dog-outdoor',
          scope: PetGuideScope.dogOnly,
          title: '出行与身份',
          conclusion: '出门就牵引，登记与免疫按当地法规办。',
          points: [
            '胸背或项圈以"两指可插入"为准，太松会挣脱、太紧会磨毛。',
            '犬只登记与狂犬免疫按当地《养犬管理条例》执行，随身带上免疫证明。',
            '牵引绳选 1.5–2 米固定长度，伸缩绳在马路与电梯里不要用。',
            '出门带拾便袋与水，夏天避开正午的柏油路面（会烫伤脚垫）。',
          ],
          sources: [PetGuideSource.chinaImmunization, PetGuideSource.aaha],
        ),
      ],
    ),
    PetGuideSection(
      id: PetGuideSectionId.diet,
      title: '科学饮食',
      lead: '吃对了，一半的健康问题就不会发生',
      accent: PetGuideAccent.eat,
      cards: [
        petGuideCardLifeStageFood,
        PetGuideCard(
          id: 'dog-feeding-amount',
          scope: PetGuideScope.dogOnly,
          title: '喂食量与频率',
          conclusion: '定时定量，零食不超过一天总热量的 10%。',
          points: [
            '幼犬 3–4 餐 / 天，成年犬 1–2 餐 / 天，时间固定。',
            '包装上的建议量只是起点，按体况评分（BCS 5 分制取 4–5 分）上下调。',
            '每周摸一次肋骨：摸得到但看不出来是合适的。',
            '零食算进总热量，训练用的零食要相应减少主粮。',
          ],
          sources: [PetGuideSource.nutrition],
        ),
        PetGuideCard(
          id: 'dog-water',
          scope: PetGuideScope.dogOnly,
          title: '饮水',
          conclusion: '成年犬每天大约 50–60 毫升 / 公斤体重。',
          points: [
            '例如 10 公斤的狗约 500–600 毫升 / 天，夏天与运动日会明显更多。',
            '干粮喂养要比湿粮喂养喝得更多；水碗每天换水、每天洗。',
            '家里多点位放水碗，出门带便携水壶。',
            '饮水量突然翻倍或骤减都要记录并咨询兽医（可能是肾病、糖尿病或发热）。',
          ],
          sources: [PetGuideSource.nutrition, PetGuideSource.aaha],
        ),
        PetGuideCard(
          id: 'dog-food-switch',
          scope: PetGuideScope.dogOnly,
          title: '换粮与喂食器',
          conclusion: '七日换粮法，一步都不跳。',
          points: [
            '第 1–2 天 25% 新粮，第 3–4 天 50%，第 5–6 天 75%，第 7 天全换。',
            '出现腹泻就退回上一档，放慢两天再继续。',
            '换粮期先手动喂，稳定后再把全天餐次排进毛球喂食器的出粮计划。',
            '喂食器漏粮或卡粮会在设备页提示，出门前确认一次余粮。',
          ],
          sources: [PetGuideSource.nutrition],
        ),
      ],
    ),
    PetGuideSection(
      id: PetGuideSectionId.behavior,
      title: '行为管理',
      lead: '奖励你要的行为，不去惩罚你不要的',
      accent: PetGuideAccent.policy,
      cards: [
        PetGuideCard(
          id: 'dog-positive-reinforcement',
          scope: PetGuideScope.dogOnly,
          title: '正向强化',
          conclusion: '3 秒内给到奖励，它才知道自己做了什么。',
          points: [
            '先用一个标记词（"好"）或响片标记，再立刻给零食，顺序不能反。',
            '每次训练不超过 5 分钟，一天分 2–3 次，比一次练半小时有效得多。',
            '不打骂、不罚站、不按头——惩罚会升高恐惧与攻击风险，还会破坏信任。',
            '不想要的行为用"转移"代替"制止"：叫它做一个你会奖励的动作。',
          ],
          sources: [PetGuideSource.fearFree, PetGuideSource.aaha],
        ),
        PetGuideCard(
          id: 'dog-socialization',
          scope: PetGuideScope.dogOnly,
          title: '社会化窗口',
          conclusion: '3–16 周是黄金期，错过要慢慢补。',
          points: [
            '每次只加一个新刺激：新声音、新地面、新人、新同类。',
            '保持"它还能吃到零食"的距离，吃不下就说明太近了。',
            '疫苗未完成前不要进犬只密集场所，可以抱着它看世界、听声音。',
            '错过窗口不要硬推，用更小的步子、更多的奖励慢慢补。',
          ],
          sources: [PetGuideSource.aaha, PetGuideSource.fearFree],
        ),
        PetGuideCard(
          id: 'dog-energy',
          scope: PetGuideScope.dogOnly,
          title: '精力消耗与拆家',
          conclusion: '先消耗精力，再教替代行为。',
          points: [
            '每天 2 次嗅闻散步：15 分钟嗅闻消耗的精力约等于 1 小时快走。',
            '给可啃咬的替代物，把"咬家具"的动机转移到能咬的东西上。',
            '扑咬时立刻停止互动 10 秒——撤走"好玩的结果"比喊叫有用。',
            '4–6 月龄换牙期咬得最凶，冰镇过的咬胶能缓解牙龈不适。',
          ],
          sources: [PetGuideSource.aaha, PetGuideSource.fearFree],
        ),
        PetGuideCard(
          id: 'dog-separation',
          scope: PetGuideScope.dogOnly,
          title: '独处与分离焦虑',
          conclusion: '从离开 30 秒开始练，别从两小时开始。',
          points: [
            '出门前 10 分钟不互动、回家后先冷静再打招呼，进出都"平平淡淡"。',
            '从 30 秒 → 2 分钟 → 10 分钟逐档拉长，每次回来都保持平淡。',
            '留嗅闻玩具或漏食球，把独处和「有好事发生」关联起来。',
            '如果出现持续嚎叫、破坏门窗、随地排泄，要就医评估——这不是"记仇"。',
          ],
          sources: [PetGuideSource.aaha, PetGuideSource.fearFree],
        ),
      ],
    ),
    PetGuideSection(
      id: PetGuideSectionId.health,
      title: '健康管理',
      lead: '疫苗、驱虫、体检，加一条不能等的红线',
      accent: PetGuideAccent.breed,
      cards: [
        PetGuideCard(
          id: 'dog-vaccine',
          scope: PetGuideScope.dogOnly,
          title: '疫苗与免疫',
          conclusion: '基础免疫期间别去犬只密集场所，打完再放开社交；狂犬按法规打。',
          points: [
            '幼犬基础免疫覆盖犬瘟、细小、腺病毒、副流感，按程序打完（至少 3 针，最后一针不早于 16 周龄）。',
            '狂犬疫苗按当地法规强制接种，也是办犬证的前置条件。',
            '成年后核心疫苗每 3 年加强，狂犬按当地规定每年 1 针。',
            '接种当天不洗澡、不剧烈运动，回家观察 24 小时。',
          ],
          sources: [PetGuideSource.chinaImmunization, PetGuideSource.aaha],
        ),
        PetGuideCard(
          id: 'dog-breed-risk',
          scope: PetGuideScope.dogOnly,
          title: '按体型看高发风险',
          conclusion: '不同的狗，要提前防的病不一样。',
          points: [
            '大型犬与深胸犬防胃扭转：用慢食碗、饭后 1 小时不做剧烈运动。',
            '短吻犬（法斗、巴哥、英斗）防呼吸道与中暑，夏天少出门、不剧烈跑。',
            '柯基、腊肠防椎间盘突出：少跳沙发、少上下楼梯、控制体重。',
            '中大型犬关注髋关节，幼年期避免过度跳跃与打滑的地面。',
          ],
          sources: [PetGuideSource.aaha],
        ),
        petGuideCardDeworming,
        petGuideCardHealthCheck,
        PetGuideCard(
          id: 'dog-emergency',
          scope: PetGuideScope.dogOnly,
          title: '要立刻就医',
          conclusion: '出现任何一条，别等明天。',
          points: [
            '误食禁食清单里的东西、误吞异物或药物。',
            '抽搐、意识不清、突然无法站立。',
            '呼吸困难、舌头或牙龈发白 / 发紫。',
            '持续呕吐或腹泻超过 24 小时，或呕吐物带血。',
            '中暑：喘个不停、体温超过 40℃、走路摇晃。',
            '腹部突然膨大 + 干呕却吐不出（胃扭转，分钟级急症，立刻送医）。',
            '大出血、被车撞、从高处坠落——即使看起来没事也要拍片。',
          ],
          sources: [PetGuideSource.emergency, PetGuideSource.poison],
          alert: true,
        ),
      ],
    ),
  ],
);
