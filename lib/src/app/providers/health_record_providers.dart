import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../health_record/health_record_messages.dart';
import '../../health_record/health_record_notifier.dart';
import '../../health_record/health_record_store.dart';
import 'app_providers.dart';
import 'device_ui_providers.dart';

/// 「记数据」文案目录（语言跟随全局 `AppConfig.language`）。
final healthRecordMessagesProvider = Provider<HealthRecordMessages>(
  (ref) => HealthRecordMessages(ref.watch(appConfigProvider).language),
);

/// 「记数据」的时钟：详情页按它算「今天」与记录时刻，预览 / 用例可注入固定时间。
final healthRecordClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// 「记数据」的本机缓存（`shared_preferences`，按 petId 分档）。
final healthRecordStoreProvider = Provider<HealthRecordStore>(
  (ref) => HealthRecordStore(
    ref.watch(sharedPreferencesProvider),
    clock: ref.watch(healthRecordClockProvider),
  ),
);

/// 某只宠物的四项记录（family 参数 = `petId`）。
///
/// 页面只 watch 这一份状态：今天合计、今天的记录列表、记录后的刷新都从这里来；
/// 写入走 [HealthRecordNotifier.add]，不另存页面副本。
final healthRecordStateProvider =
    NotifierProvider.family<HealthRecordNotifier, HealthRecordState, String>(
      HealthRecordNotifier.new,
    );
