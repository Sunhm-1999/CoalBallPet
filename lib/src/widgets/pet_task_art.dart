import '../home/home_models.dart';
import '../orders/pet_daily_plan.dart';
import '../pet_care/pet_care_models.dart';
import '../theme/pet_tokens.dart';

/// 「陪他成长（任务中心）」任务卡的**配图登记表**（用户口径 2026-10-12）。
///
/// 一页任务全是文字读起来枯燥：每条任务在行首补一张方形配图（见
/// `PetTaskCard.imageAsset`），遛弯那张是「人牵着狗在散步」、玩耍那张是
/// 「人陪着狗玩飞盘」——一眼看出这条在做什么，不用逐行读文案。
///
/// 犬版 13 张 + 猫版 12 张默认是**程序生成**的扁平矢量插画
/// （`tool/generate_task_card_art.py`，512×512 WebP），已经入包并登记在下面三张表里；
/// 想换成照片素材就按 `output/imagegen/task_cards/任务卡配图提示词.md` 出同名图覆盖，
/// 代码一行不用改。
///
/// 例外（2026-10-27 用户口径）：**犬版与猫版「每日必做」共 11 张已全部换成成品插画**
/// （相同规格 512×512 WebP、同名覆盖）。犬版六张：`task-daily-walk-dog.webp`
/// （陪它遛弯）、`task-daily-sniff-dog.webp`（陪它闻闻找找）、`task-daily-play-dog.webp`
/// （陪它玩耍）、`task-daily-meals-dog.webp`（给它吃饭，用户原图「给它吃饭.png」）、
/// `task-daily-water-dog.webp`（给它换水）与 `task-daily-toilet-dog.webp`（看看它的便便，
/// 用户原图「看看它的便便.png」）；猫版五张：`task-daily-sniff-cat.webp`（陪它闻闻找找，
/// 用户原图「陪它闻闻找找.png」）、`task-daily-play-cat.webp`（陪它玩耍，用户原图
/// 「陪它玩耍.png」）、`task-daily-meals-cat.webp`（给它吃饭，用户原图「给它吃饭.png」）、
/// `task-daily-water-cat.webp`（给它换水，用户原图「给它换水.png」）与
/// `task-daily-toilet-cat.webp`（看看它的便便，用户原图「看看它的便便.png」）。
///
/// 2026-10-28 用户给了**第二批「每日必做」成品插画**，仍按同名覆盖成 512×512 WebP：
/// 犬版六张（`app资源/任务中心插画/每日必做/狗/` 下 1536×1536 PNG：给它吃饭 / 给它换水 /
/// 看看它的便便 / 陪它玩耍 / 陪它遛弯 / 陪它闻闻找找）与猫版五张（同路径 `猫/`：给它吃饭 /
/// 给它换水 / 看看它的便便 / 陪它玩耍 / 陪它闻闻找找）。两批共同点是**同一物种的几条任务
/// 里，人和猫狗是同一套**（第一批每张的主角都不是同一只，一列看下来像几张不相干的画）。
/// 常量与下方登记表均未改动。
///
/// 同日还给了**「动作学习」初级班 20 张**（`app资源/任务中心插画/动作学习/{狗,猫}/` 下
/// 1536×1536 PNG），按 `task-learning-<课程id小写>-<物种>.webp` 转成 512×512 WebP 入包，
/// 并在下方 `_course` 表登记：犬 16 门 + 猫 4 门。剩下 68 门（中级 / 高级 / 精英）仍回退
/// 通用图 `taskLearningTrain{Dog,Cat}`。注意这批图里有一半带中文口令气泡（「真棒!」「停」
/// 「禁止」…），在练习卡 64dp 行首只能当画面点缀，字看不清。
///
/// **「日常护理」**里犬版洗澡 `task-care-bath-dog.webp`（用户原图「洗澡美容.png」）、犬版
/// 剪指甲 `task-care-nails-dog.webp`（用户原图「剪指甲.png」）、犬版耳部清洁
/// `task-care-ears-dog.webp`（用户原图「耳部清洁.png」）、犬版口腔洁牙
/// `task-care-dental-dog.webp`（用户原图「口腔洁牙.png」）与犬版驱虫
/// `task-care-deworming-dog.webp`（用户原图「驱虫.png」），以及体检 / 疫苗两行
/// （`store-task-checkup.webp` / `store-task-vaccine.webp`，用户原图「年度体检.png」与
/// 「疫苗.png」）也已换成成品插画（2026-10-27）；体检 / 疫苗另有**猫版**独立成品插画
/// `task-care-checkup-cat.webp`（用户原图「年度体检.png」猫版）与
/// `task-care-vaccine-cat.webp`（用户原图「打疫苗.png」），猫账号走 [checkup] / [vaccine]；
/// 猫版驱虫 `task-care-deworming-cat.webp`（用户原图「驱虫.png」猫版）、猫版口腔洁牙
/// `task-care-dental-cat.webp`（用户原图「口腔洁牙.png」猫版）、猫版耳部清洁
/// `task-care-ears-cat.webp`（用户原图「耳部清洁.png」猫版）与猫版剪指甲
/// `task-care-nails-cat.webp`（用户原图「剪指甲.png」猫版）与猫版洗澡
/// `task-care-bath-cat.webp`（用户原图「洗澡美容.png」猫版）也已换成成品插画。
///
/// 2026-10-28 「日常护理」**犬猫两版七张各自又整体换了第二批**（`app资源/任务中心插画/
/// 日常护理/{狗,猫}/` 下 1536×1536 PNG，同名覆盖成 512×512 WebP）：洗澡美容 / 耳部清洁 /
/// 口腔洁牙 / 剪指甲 / 驱虫 / 打疫苗 / 年度体检，与上面那七张一一对应。犬版的疫苗 / 体检
/// 覆盖的仍是共享资源 `store-task-vaccine.webp` / `store-task-checkup.webp`（狗与未知物种
/// 共用），猫版覆盖自己的 `task-care-*-cat.webp`。两批里同一物种的宠物与主人都换成了同一套。
/// **梳毛两张（`task-care-brushing-{dog,cat}.webp`）没给新图**，仍是程序生成的矢量图。
///
/// 其余护理项（犬版梳毛，猫版梳毛）与「动作学习」入口仍是
/// 程序生成的扁平矢量图。重跑 `generate_task_card_art.py` 会把上面这些成品插画覆盖回
/// 矢量图，保留时先备份。
///
/// 没登记的条目返回 null，卡片行首**不占位**（不摆灰块、不留白洞），清单节奏与卡高
/// 跟没有配图时完全一致——`unknown`（老数据里没存物种的宠物）现在就是这样。
///
/// 配图**按物种分开**：「每日必做」与「日常护理」的文案本身分犬 / 猫两套（猫那条是
/// 「用逗猫棒陪它追逐」「清理猫砂盆」），给猫账号摆一张狗的插画是错的，所以这里按
/// [HomePetSpecies] 精确取图，没登记的物种返回 null（不拿另一物种的图顶替）。
abstract final class PetTaskArt {
  /// 「每日必做」清单的配图（按当前宠物的物种取：犬 6 条 / 猫 5 条）。
  static String? daily(
    PetDailyActivity activity, {
    required HomePetSpecies species,
  }) => _daily[species]?[activity];

  /// 「日常护理」六个护理项的配图（洗澡 / 梳毛 / 耳部 / 口腔 / 指甲 / 驱虫）。
  static String? care(PetCareKind kind, {required HomePetSpecies species}) =>
      _care[species]?[kind];

  /// 「日常护理」**体检**行的配图：猫账号取猫版成品插画，狗与未知物种取共享图。
  static String checkup({required HomePetSpecies species}) =>
      _checkup[species] ?? PetAssets.storeTaskCheckup;

  /// 「日常护理」**疫苗**行的配图：猫账号取猫版成品插画，狗与未知物种仍取共享图。
  static String vaccine({required HomePetSpecies species}) =>
      _vaccine[species] ?? PetAssets.storeTaskVaccine;

  static const _daily = <HomePetSpecies, Map<PetDailyActivity, String>>{
    HomePetSpecies.dog: <PetDailyActivity, String>{
      PetDailyActivity.walk: PetAssets.taskDailyWalkDog,
      PetDailyActivity.sniff: PetAssets.taskDailySniffDog,
      PetDailyActivity.play: PetAssets.taskDailyPlayDog,
      PetDailyActivity.meals: PetAssets.taskDailyMealsDog,
      PetDailyActivity.water: PetAssets.taskDailyWaterDog,
      PetDailyActivity.toilet: PetAssets.taskDailyToiletDog,
    },
    HomePetSpecies.cat: <PetDailyActivity, String>{
      PetDailyActivity.sniff: PetAssets.taskDailySniffCat,
      PetDailyActivity.play: PetAssets.taskDailyPlayCat,
      PetDailyActivity.meals: PetAssets.taskDailyMealsCat,
      PetDailyActivity.water: PetAssets.taskDailyWaterCat,
      PetDailyActivity.toilet: PetAssets.taskDailyToiletCat,
    },
  };

  static const _care = <HomePetSpecies, Map<PetCareKind, String>>{
    HomePetSpecies.dog: <PetCareKind, String>{
      PetCareKind.bath: PetAssets.taskCareBathDog,
      PetCareKind.brushing: PetAssets.taskCareBrushingDog,
      PetCareKind.ears: PetAssets.taskCareEarsDog,
      PetCareKind.dental: PetAssets.taskCareDentalDog,
      PetCareKind.nails: PetAssets.taskCareNailsDog,
      PetCareKind.deworming: PetAssets.taskCareDewormingDog,
    },
    HomePetSpecies.cat: <PetCareKind, String>{
      PetCareKind.bath: PetAssets.taskCareBathCat,
      PetCareKind.brushing: PetAssets.taskCareBrushingCat,
      PetCareKind.ears: PetAssets.taskCareEarsCat,
      PetCareKind.dental: PetAssets.taskCareDentalCat,
      PetCareKind.nails: PetAssets.taskCareNailsCat,
      PetCareKind.deworming: PetAssets.taskCareDewormingCat,
    },
  };

  /// 体检行：狗版用共享成品插画，猫版有自己的成品插画。
  static const _checkup = <HomePetSpecies, String>{
    HomePetSpecies.dog: PetAssets.storeTaskCheckup,
    HomePetSpecies.cat: PetAssets.taskCareCheckupCat,
  };

  /// 疫苗行：狗版用共享成品插画，猫版有自己的成品插画。
  static const _vaccine = <HomePetSpecies, String>{
    HomePetSpecies.dog: PetAssets.storeTaskVaccine,
    HomePetSpecies.cat: PetAssets.taskCareVaccineCat,
  };
}
