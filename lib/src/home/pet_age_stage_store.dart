import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_log.dart';
import 'pet_age_stage.dart';

/// 宠物**建档时指定 / 识别出的年龄阶段**的本机兜底存储。
///
/// 为什么需要它（2026-12-02）：服务端的 `pet` 表 / proto / 网关目前都还没有
/// `ageStage` 字段（`codex/api/service_gateway_api.md` 标的是「服务端待实现」，
/// `furball_home_server` 里只有识别操作表有 `age_stage`）。所以现在建档请求即使带上
/// 年龄阶段也存不下来，保存后只能拿出生日期反推——用户看到的是「建档页是幼年，
/// 宠物卡却按 1 岁播成年」。
///
/// 这一份是**过渡期的本机桥**：建档成功后按 `petId` 记下当时用的档位，首页 / 小屋 /
/// 详情优先读它；服务端字段落地后，`HomePet.ageStage`（服务端值）优先于本机值，
/// 本机值只补服务端没给的那一段，清理时直接删掉这个 store 即可。
///
/// 它不是全局单例：由 Provider 注入，测试 / 预览可 override；写失败不阻断建档。
abstract interface class PetAgeStageStore {
  /// 读出全部本机档位（`petId` → 档位）；读不到 / 脏值一律跳过，不抛错。
  Future<Map<String, PetAgeStage>> readAll();

  /// 记下某只宠物的档位；失败只记日志，不影响建档成功。
  Future<void> write(String petId, PetAgeStage stage);
}

/// 本机兜底存储键前缀（宠物删除清理也读这一份，避免两处字符串漂移）。
const String petAgeStageKeyPrefix = 'pet_age_stage.v1.';

/// `shared_preferences` 实现：键前缀 [petAgeStageKeyPrefix]。
final class SharedPreferencesPetAgeStageStore implements PetAgeStageStore {
  const SharedPreferencesPetAgeStageStore(this._preferences);

  final Future<SharedPreferences> _preferences;

  @override
  Future<Map<String, PetAgeStage>> readAll() async {
    try {
      final preferences = await _preferences;
      final result = <String, PetAgeStage>{};
      for (final key in preferences.getKeys()) {
        if (!key.startsWith(petAgeStageKeyPrefix)) continue;
        final stage = PetAgeStage.fromWireValue(preferences.getString(key));
        if (stage == null) continue;
        final petId = key.substring(petAgeStageKeyPrefix.length).trim();
        if (petId.isEmpty) continue;
        result[petId] = stage;
      }
      return result;
    } catch (error) {
      appLog('读取宠物年龄阶段本机兜底失败：$error');
      return const <String, PetAgeStage>{};
    }
  }

  @override
  Future<void> write(String petId, PetAgeStage stage) async {
    final id = petId.trim();
    if (id.isEmpty) return;
    try {
      final preferences = await _preferences;
      await preferences.setString('$petAgeStageKeyPrefix$id', stage.wireValue);
    } catch (error) {
      // 本机兜底写失败不影响建档；服务端字段落地后会以服务端为准。
      appLog('写入宠物年龄阶段本机兜底失败（petId=$id）：$error');
    }
  }
}
