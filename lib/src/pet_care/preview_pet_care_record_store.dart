import 'pet_care_models.dart';
import 'pet_care_record_store.dart';

/// 与门店演示数据一起装配；示例只参与读取，不写入用户的持久化记录。
final class PreviewPetCareRecordStore implements PetCareRecordStore {
  PreviewPetCareRecordStore(this._store, {DateTime? referenceDate})
    : _referenceDate = referenceDate ?? DateTime.now();

  final PetCareRecordStore _store;
  final DateTime _referenceDate;

  @override
  Future<List<PetCareRecord>> load(String petId) async {
    final saved = await _store.load(petId);
    final savedKinds = saved.map((record) => record.kind).toSet();
    return List<PetCareRecord>.unmodifiable([
      // (护理项, 距今天数, 来源, 门店名)。门店只补在到店核销的那条上，
      // 手动记录的护理不带门店，档案里也就不会编出一个「去哪做的」。
      for (final (kind, daysAgo, source, storeName) in const [
        (PetCareKind.bath, 12, PetCareRecordSource.storeCheckIn, '极宠家 · 天元西路店'),
        (PetCareKind.bath, 36, PetCareRecordSource.manual, ''),
        (
          PetCareKind.bath,
          67,
          PetCareRecordSource.storeCheckIn,
          '珍爱宠物医院 · 江宁店',
        ),
        (PetCareKind.bath, 96, PetCareRecordSource.manual, ''),
        (PetCareKind.brushing, 1, PetCareRecordSource.manual, ''),
        (PetCareKind.ears, 4, PetCareRecordSource.manual, ''),
        // 驱虫：让备忘录上的「该驱虫了」写得出「上一次是哪年哪月哪日、距今多久」
        // （演示链路专用；接真实门店仓库后本类整体停用）。
        (PetCareKind.deworming, 40, PetCareRecordSource.manual, ''),
      ])
        if (!savedKinds.contains(kind))
          PetCareRecord(
            petId: petId,
            kind: kind,
            occurredAtUtc: DateTime(
              _referenceDate.year,
              _referenceDate.month,
              _referenceDate.day - daysAgo,
              10,
            ).toUtc(),
            source: source,
            storeName: storeName,
          ),
      ...saved,
    ]);
  }

  @override
  Future<void> save(PetCareRecord record) => _store.save(record);
}
