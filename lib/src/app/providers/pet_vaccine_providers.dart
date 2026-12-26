import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../pet_vaccine/pet_vaccine_messages.dart';
import '../../pet_vaccine/pet_vaccine_record_store.dart';
import '../../pet_vaccine/pet_vaccine_records_notifier.dart';
import 'app_providers.dart';
import 'device_ui_providers.dart';

/// 疫苗清单 / 疫苗本的文案目录。
final petVaccineMessagesProvider = Provider<PetVaccineMessages>(
  (ref) => PetVaccineMessages(ref.watch(appLanguageProvider)),
);

/// 疫苗本仓库：当前只有本机实现。
///
/// 服务端护理记录契约的 `kind` 没有疫苗枚举（见 `pet_vaccine_record_store.dart`），
/// 所以在后端补字段之前不组装远端实现，避免客户端单方面发明接口（AGENTS §36）。
final petVaccineRecordStoreProvider = Provider<PetVaccineRecordStore>(
  (ref) => SharedPreferencesPetVaccineRecordStore(
    ref.watch(sharedPreferencesProvider),
  ),
);

/// 单只宠物的疫苗本。
final petVaccineRecordsProvider =
    NotifierProvider.family<
      PetVaccineRecordsNotifier,
      PetVaccineRecordsState,
      String
    >(PetVaccineRecordsNotifier.new);
