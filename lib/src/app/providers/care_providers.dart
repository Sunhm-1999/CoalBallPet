import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../care/care_messages.dart';
import 'app_providers.dart';

/// 日常护理 / 护理笔记文案目录：跟随全局语言；未配置时按中文（与其它目录同一口径）。
///
/// 2026-11-04 服务端下线旧护理预约接口后，原来的 `care_flow_providers.dart` 只剩
/// 这一条目录 Provider（旧的门店 / 时段 / 预约单流程状态与「我的预约」台账一起
/// 删除），因此独立成本文件——到店服务的文案目录是 `merchant_messages.dart` 的
/// `MerchantMessages`。
final careFlowMessagesProvider = Provider<CareFlowMessages>((ref) {
  final language = ref.watch(appConfigProvider).language;
  return CareFlowMessages(language);
});
