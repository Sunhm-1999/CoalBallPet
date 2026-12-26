/// 新手指南 · **猫版**内容（17 张卡：环境准备 4 / 科学饮食 4 / 行为管理 4 / 健康管理 5）。
///
/// 骨架与犬版**逐格同构**（同四章、同卡数），切换物种时滚动位置可保留。
/// 犬猫同一句话的卡从 `pet_guide_content_shared.dart` 引用，只写一次；
/// 带猫专属数字与动作的卡写在这里（`PetGuideScope.catOnly`）。
library;

import '../theme/pet_tokens.dart';
import 'pet_guide_content_shared.dart';
import 'pet_guide_models.dart';

PetGuideVersion petGuideCatVersion() => PetGuideVersion(
  species: PetGuideSpecies.cat,
  coverAsset: PetAssets.petGuideCoverCat,
  sections: [
    PetGuideSection(
      id: PetGuideSectionId.environment,
      title: '环境准备',
      lead: '到家前 3 天，先把一个安全的家准备好',
      accent: PetGuideAccent.guide,
      cards: [
        petGuideCardHomeSafety,
        PetGuideCard(
          id: 'cat-space',
          scope: PetGuideScope.catOnly,
          title: '砂盆与垂直空间',
          conclusion: '砂盆数量是猫数加一，还要有高处可去。',
          points: [
            '砂盆数 = 猫数 + 1，位置安静、能看到门口、远离食碗与水碗。',
            '每天铲屎、每周换砂、每月洗盆；砂盆不洁是乱尿的第一大原因。',
            '给高低差：猫爬架、窗台、柜顶，猫需要"从上往下看"的安全感。',
            '抓板竖直与水平各一，放在它已经抓的地方旁边，而不是你想放的地方。',
          ],
          sources: [PetGuideSource.catEnvironment, PetGuideSource.aaha],
        ),
        PetGuideCard(
          id: 'cat-exercise',
          scope: PetGuideScope.catOnly,
          title: '玩耍与晒太阳',
          conclusion: '室内猫的运动靠狩猎游戏，一天两次。',
          points: [
            '每天 2 次 × 10–15 分钟逗猫棒，要让它完整走完潜行、扑、抓、咬。',
            '玩完给一小口零食或一顿饭，把"狩猎"收尾成"吃到"，它才满足。',
            '留一个能晒到太阳的位置；猫靠日光调节作息与情绪。',
            '窗边要有可以看外面的位置，但窗户必须装好防护网。',
          ],
          sources: [PetGuideSource.catEnvironment, PetGuideSource.aaha],
        ),
        PetGuideCard(
          id: 'cat-carrier',
          scope: PetGuideScope.catOnly,
          title: '外出与猫包',
          conclusion: '硬壳航空箱，不要抱着出门。',
          points: [
            '猫包平时就放在家里开着门，铺上它熟悉的垫子当窝，别只在去医院时才拿出来。',
            '受惊挣脱是猫走失的第一大原因，出门全程在箱内、扣好箱门。',
            '箱内放一件有你气味的旧衣服，能明显降低应激。',
            '外出用胸背 + 防脱扣，不要只用颈圈。',
          ],
          sources: [PetGuideSource.fearFree, PetGuideSource.catEnvironment],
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
          id: 'cat-feeding-amount',
          scope: PetGuideScope.catOnly,
          title: '喂食量与频率',
          conclusion: '定时定量，不建议长期自由采食。',
          points: [
            '幼猫 3–4 餐 / 天，成年猫 2–3 餐 / 天，时间固定。',
            '自由采食容易吃过量——猫的肥胖是糖尿病与关节问题的头号推手。',
            '按体况评分（BCS 5 分制取 4–5 分）调量，每周称一次体重。',
            '湿粮占比高一些：补水、护泌尿，也更符合猫的天然食欲。',
          ],
          sources: [PetGuideSource.nutrition, PetGuideSource.aaha],
        ),
        PetGuideCard(
          id: 'cat-water',
          scope: PetGuideScope.catOnly,
          title: '饮水',
          conclusion: '猫天生渴感低，要主动"骗水"。',
          points: [
            '参考量：每天约 45–60 毫升 / 公斤体重，含食物里的水；湿粮能贡献近一半。',
            '循环饮水机 + 多点位水碗（远离食碗与砂盆），流动的水更能吸引它。',
            '水碗每天换水、每天洗，陶瓷或不锈钢比塑料更不容易引起下巴问题。',
            '看尿团数量比看喝水量更准：尿团突然变多、变小或消失都要就医。',
          ],
          sources: [PetGuideSource.catEnvironment, PetGuideSource.nutrition],
        ),
        PetGuideCard(
          id: 'cat-food-switch',
          scope: PetGuideScope.catOnly,
          title: '换粮与喂食器',
          conclusion: '同样七日换粮，湿粮要当面喂。',
          points: [
            '第 1–2 天 25% 新粮，第 3–4 天 50%，第 5–6 天 75%，第 7 天全换。',
            '猫对口感与温度敏感，湿粮可以隔水温到接近体温（不要微波，受热不均会烫嘴）。',
            '喂食器只放干粮，湿粮仍然当面喂并按时收走。',
            '换粮期出现软便先退回上一档，并检查是不是零食给多了。',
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
          id: 'cat-positive-reinforcement',
          scope: PetGuideScope.catOnly,
          title: '正向强化',
          conclusion: '猫也训练得了，只是回合要更短。',
          points: [
            '用零食或冻干当奖励，3 秒内给到，一次 1–2 分钟就够。',
            '用响片或固定口令标记"对了"，再给奖励。',
            '不打、不喷水、不吼——猫会把恐惧和你本人关联起来。',
            '不想要的行为用环境调整解决（换个位置、加个抓板），而不是制止它。',
          ],
          sources: [PetGuideSource.fearFree, PetGuideSource.catEnvironment],
        ),
        PetGuideCard(
          id: 'cat-socialization',
          scope: PetGuideScope.catOnly,
          title: '社会化窗口',
          conclusion: '2–9 周是黄金期，比狗更短。',
          points: [
            '重点是接触不同的人、被温柔抚摸、适应各种声音与地面。',
            '每天几次、每次几分钟，让不同的人（含戴帽子、撑伞、穿外套的样子）轮流接触。',
            '让它自己决定靠近还是退开，不强行抱、不追着摸。',
            '错过窗口的猫要更慢：一次一个新事物，每次都以零食收尾。',
          ],
          sources: [PetGuideSource.catEnvironment, PetGuideSource.fearFree],
        ),
        PetGuideCard(
          id: 'cat-energy',
          scope: PetGuideScope.catOnly,
          title: '精力消耗与抓挠',
          conclusion: '抓挠不是报复，是标记与磨爪。',
          points: [
            '每天 2 次完整狩猎序列：潜行 → 扑 → 抓 → 咬 → "吃掉"。',
            '漏食球、嗅闻垫、纸箱能把进食变成工作，白天独处时尤其有用。',
            '抓板要够高够稳（立起来比它伸展时还高），材质试剑麻、瓦楞、地毯三种。',
            '它抓沙发时不要喊，把抓板挪到沙发旁边，并在抓板上给奖励。',
          ],
          sources: [PetGuideSource.catEnvironment, PetGuideSource.aaha],
        ),
        PetGuideCard(
          id: 'cat-litter-issue',
          scope: PetGuideScope.catOnly,
          title: '乱尿先查原因',
          conclusion: '先排除疾病，再改环境，最后才是行为训练。',
          points: [
            '三大原因：砂盆不洁或数量不足、泌尿系统疾病、应激（搬家、新成员、换砂）。',
            '先去医院排石、查尿——尤其是公猫，乱尿常常是疼痛的信号。',
            '环境侧：增加砂盆、换回原来的砂、把砂盆挪到安静处。',
            '标记性喷尿与排尿姿势不同：喷尿是站着、尾巴抖、喷在垂直面上。',
          ],
          sources: [PetGuideSource.catEnvironment, PetGuideSource.aaha],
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
          id: 'cat-vaccine',
          scope: PetGuideScope.catOnly,
          title: '疫苗与免疫',
          conclusion: '猫瘟对幼猫致死率高，免疫没打完不进多猫环境。',
          points: [
            '幼猫基础免疫覆盖猫瘟、猫疱疹、猫杯状，按程序打完（至少 3 针，最后一针不早于 16 周龄）。',
            '狂犬疫苗按当地法规接种；纯室内猫也建议打。',
            '成年后核心疫苗每 3 年加强；高风险猫（多猫 / 外出）按医生意见每年加强，狂犬按当地规定。',
            '接种当天不洗澡、不换环境，回家观察 24 小时。',
          ],
          sources: [PetGuideSource.chinaImmunization, PetGuideSource.aaha],
        ),
        PetGuideCard(
          id: 'cat-breed-risk',
          scope: PetGuideScope.catOnly,
          title: '猫的高发风险',
          conclusion: '公猫尿闭是急症，几分钟都等不得。',
          points: [
            '公猫尿道阻塞：频繁蹲砂盆却尿不出、叫、舔生殖器——数小时内可致命。',
            '慢性肾病与甲亢在中老年猫里高发，靠年度血检与尿检早发现。',
            '肥厚型心肌病（HCM）有品种倾向（缅因、布偶、英短），必要时做心脏超声。',
            '肥胖是猫第一号慢病推手：控制体重比补任何营养品都有用。',
          ],
          sources: [PetGuideSource.aaha, PetGuideSource.emergency],
        ),
        petGuideCardDeworming,
        petGuideCardHealthCheck,
        PetGuideCard(
          id: 'cat-emergency',
          scope: PetGuideScope.catOnly,
          title: '要立刻就医',
          conclusion: '出现任何一条，别等明天。',
          points: [
            '误食禁食清单里的东西、误吞异物（线、针、皮筋、塑料袋）。',
            '抽搐、意识不清、突然无法站立。',
            '张口呼吸或呼吸急促——猫呼吸窘迫的典型表现，非常危险。',
            '公猫频繁蹲砂盆却尿不出，或超过 12 小时没有排尿。',
            '持续呕吐或腹泻超过 24 小时，或呕吐物带血。',
            '后肢突然瘫痪、惨叫、后腿发凉（动脉血栓，分钟级急症）。',
            '大出血、从高处坠落——即使看起来没事也要拍片。',
          ],
          sources: [PetGuideSource.emergency, PetGuideSource.poison],
          alert: true,
        ),
      ],
    ),
  ],
);
