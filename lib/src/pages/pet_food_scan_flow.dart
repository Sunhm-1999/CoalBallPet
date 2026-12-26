import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../analytics/analytics_client.dart';
import '../analytics/analytics_registry.dart';
import '../analytics/analytics_sampler.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/pet_food_scan_providers.dart';
import '../home/home_models.dart';
import '../pet_food/pet_food_messages.dart';
import '../pet_food/pet_food_models.dart';
import '../pet_food/pet_food_scan_agent.dart';
import '../theme/pet_page_transitions.dart';
import '../widgets/furball_confirm_dialog.dart';
import 'pet_food_scan_result_page.dart';
import 'pet_photo_capture_page.dart';

/// 识别期间在拍摄页停留的最短时长：请求通常比 1.5s 慢，快的时候补足到这一档，
/// 让「正在识别…」转几圈再进结果页。
const Duration petFoodScanRecognizingHold = Duration(milliseconds: 1500);

/// 拍照识别食物的**唯一流程**：「能不能吃」页底部吸底入口与「营养搭配」页的
/// 「拍照查食物」入口共用同一条链路。
///
/// 用户口径 2026-10-20：「不需要点击能不能吃里面的拍照识别弹出的框，你要做成正式时候的
/// 逻辑，就是在拍照页面拍好点击那个确认后弹出消耗」——入口不再先弹价格说明，消耗确认挂在
/// 拍摄页的确认动作之后（`beforeConfirm`）。
///
/// 用户口径 2026-10-23：「在能不能吃的按钮左边增加现在的那个拍照识别食物的入口，点击直接
/// 到拍摄页面」——营养搭配页那个新入口点它**直达拍摄页**，不先经过「能不能吃」页；
/// 两条入口共用本函数，流程与文案不会分叉。
///
/// 流程：拍一张 → 拍摄页确认 → 余额不足才提醒 → 识别（客户端直连百炼智能体）→ 结果页。
Future<void> openPetFoodScanFlow(
  BuildContext context,
  WidgetRef ref, {
  required PetFoodAudience audience,
  required PetFoodMessageCatalog messages,
  required List<HomePet> homePets,

  /// 入口页自己持有的宠物档案：`homePets` 里还没同步到这只时用它兜底算年龄。
  HomePet? entryPet,
}) async {
  final language = ref.read(appLanguageProvider);
  await Navigator.of(context).push<void>(
    petSlideRoute<void>(
      pageBuilder: (_) => PetPhotoCapturePage(
        hint: messages.scanCameraHint,
        language: language,
        keyPrefix: 'pet-food-scan-camera',
        // 拍完先停在确认态（照片预览 + 「重新拍摄 / 确认识别」）。
        // 消耗不占按钮上方那一行（用户口径 2026-10-20：「不要在按钮上方显示需要消耗多少
        // 毛球」），也不并进按钮文案，而是**挂在确认按钮右上角的小价格角标**里；
        // 读屏语义把动作 + 消耗一次读完。
        confirmLabel: messages.scanConfirmLabel,
        // 识别期间在拍摄页转圈；完成后再进结果页。
        recognizingLabel: messages.scanRecognizingTitle,
        onConfirm: (captureContext, photo) async {
          // 埋点：拍照识别食物（04-A §12 `pet_knowledge.food_scan_submit`）。
          // `priceMinor` 按界面口径记「20 毛球」（`PetFoodMessageCatalog.scanCost`）；
          // 该页面上有价格但**没有实际扣费请求**，因此只埋提交/结果，不埋扣费成功。
          final AnalyticsOperation scanOp = ref
              .read(analyticsClientProvider)
              .begin(
                AnalyticsEventKey.foodScanSubmit,
                pageId: AnalyticsPageId.petPhotoCapture,
                flowId: AnalyticsFlowId.petKnowledge,
                params: <String, Object?>{
                  'petId': audience.id,
                  'priceMinor': PetFoodMessageCatalog.scanCost,
                },
              );
          // 识别走百炼智能体（客户端直连，见 `pet_food_scan_agent.dart`）。
          // 「正在识别…」要在**当前页**停留看得见（用户口径 2026-10-20：「点击确认识别
          // 你要再当前页面里转圈呀，转几圈进入下一页面」）：请求本身通常比 1.5s 慢，
          // 快的时候用 [petFoodScanRecognizingHold] 补足，慢的时候以真实请求为准。
          final agent = ref.read(petFoodScanAgentProvider);
          if (agent == null) {
            scanOp.fail(code: AnalyticsClientCodes.unsupported);
            await showPetFoodScanFailure(
              captureContext,
              messages,
              PetFoodScanFailureKind.notConfigured,
            );
            return;
          }
          final startedAt = DateTime.now();
          final PetFoodScanOutcome outcome;
          try {
            outcome = await agent.recognize(
              photo: photo,
              // 送的是「今天吃什么 / 营养搭配」当前选中的那只宠物（用户口径 2026-10-21），
              // 不是账号下全部宠物、也不只是「猫/狗」两个字。
              pet: petFoodScanProfileFor(
                audience,
                homePets,
                entryPet: entryPet,
              ),
            );
          } on PetFoodScanException catch (error) {
            if (error.kind == PetFoodScanFailureKind.cancelled) {
              scanOp.cancel();
            } else {
              scanOp.fail(
                code: _scanFailureCode(error.kind),
                httpStatus: error.statusCode,
              );
            }
            if (!captureContext.mounted) return;
            if (error.kind == PetFoodScanFailureKind.cancelled) return;
            await showPetFoodScanFailure(captureContext, messages, error.kind);
            return;
          }
          // 埋点：识别结果（04-A §12 `pet_knowledge.food_scan_result`）。结论取目标宠物物种
          // 那一档（能吃 / 注意 / 不能吃）。
          scanOp.ok(
            extra: <String, Object?>{
              'verdict': _verdictName(
                outcome.item.verdictFor(audience.species),
              ),
            },
          );
          final elapsed = DateTime.now().difference(startedAt);
          if (elapsed < petFoodScanRecognizingHold) {
            await Future<void>.delayed(petFoodScanRecognizingHold - elapsed);
          }
          if (!captureContext.mounted) return;
          // 用拍摄页替换成结果页：返回时直接回入口页，不会退回相机页。
          await Navigator.of(captureContext).pushReplacement<void, void>(
            petSlideRoute<void>(
              pageBuilder: (_) => PetFoodScanResultPage(
                photo: photo,
                item: outcome.item,
                targetAudience: audience,
              ),
            ),
          );
        },
      ),
    ),
  );
}

/// 识别失败的埋点机器码（04-A §12 `food_scan_result.code`）：识别走客户端直连智能体，
/// 没有服务端机器码，按失败档位给 `CLIENT_*`。
String _scanFailureCode(PetFoodScanFailureKind kind) => switch (kind) {
  PetFoodScanFailureKind.timeout => AnalyticsClientCodes.timeout,
  PetFoodScanFailureKind.network => AnalyticsClientCodes.offline,
  PetFoodScanFailureKind.cancelled => AnalyticsClientCodes.canceled,
  PetFoodScanFailureKind.badResponse => AnalyticsClientCodes.contract,
  PetFoodScanFailureKind.notConfigured => AnalyticsClientCodes.unsupported,
  PetFoodScanFailureKind.unauthorized ||
  PetFoodScanFailureKind.server => AnalyticsClientCodes.unknown,
};

/// 识别结论的标签值（`safe` / `caution` / `danger`，见 04-A §12）。
String _verdictName(PetFoodVerdict verdict) => switch (verdict) {
  PetFoodVerdict.safe => 'safe',
  PetFoodVerdict.caution => 'caution',
  PetFoodVerdict.danger => 'danger',
};

/// 把当前受众转成送识别的宠物画像。
///
/// 年龄优先取档案里的 [HomePet.ageYears]，没有就从生日现算；品种档 / 物种通用档不是
/// 账号宠物，没有生日，画像里就只带物种与品种（不拿品种名当宠物名）。
PetFoodScanPetProfile petFoodScanProfileFor(
  PetFoodAudience audience,
  List<HomePet> homePets, {
  HomePet? entryPet,
}) {
  HomePet? pet;
  for (final candidate in homePets) {
    if (candidate.petId == audience.id) {
      pet = candidate;
      break;
    }
  }
  if (pet == null && entryPet != null && entryPet.petId == audience.id) {
    pet = entryPet;
  }
  return PetFoodScanPetProfile(
    species: audience.species,
    name: audience.isGeneric ? null : audience.name,
    breed: audience.breed,
    ageYears: pet?.ageYears ?? _petAgeYearsOf(pet?.birthDate),
    sex: audience.sex,
  );
}

/// 从生日算整岁（服务端没给 `ageYears` 时兜底）。
int? _petAgeYearsOf(DateTime? birthDate) {
  if (birthDate == null) return null;
  final now = DateTime.now();
  var years = now.year - birthDate.year;
  if (now.month < birthDate.month ||
      (now.month == birthDate.month && now.day < birthDate.day)) {
    years -= 1;
  }
  return years >= 0 ? years : null;
}

/// 识别失败：在当前（拍摄）页弹一次说明，停在确认态让用户重试。
///
/// 不把异常继续往上抛：拍摄页的 `_confirm` 只在 `finally` 里复位转圈，抛出去会变成
/// 未捕获的异步错误，页面上什么提示都没有。
Future<void> showPetFoodScanFailure(
  BuildContext context,
  PetFoodMessageCatalog messages,
  PetFoodScanFailureKind kind,
) {
  final notConfigured = kind == PetFoodScanFailureKind.notConfigured;
  return showFurballNoticeDialog(
    context,
    title: notConfigured
        ? messages.scanNotConfiguredTitle
        : messages.scanFailedTitle,
    message: messages.scanFailedBody(kind),
    // 未配置时「再试一次」没有意义，给一枚「知道了」。
    confirmLabel: notConfigured
        ? messages.scanInsufficientConfirm
        : messages.scanFailedConfirm,
    icon: notConfigured ? LucideIcons.settings : LucideIcons.circleAlert,
    dialogKey: const ValueKey('pet-food-scan-failed-dialog'),
  );
}
