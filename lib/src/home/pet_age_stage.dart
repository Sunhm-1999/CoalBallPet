/// 宠物档案上的**年龄阶段**：幼年 / 成年。
///
/// 用户口径（2026-12-02）：年龄阶段不是一个可手改项——建档时取照片识别的结果
/// （`年幼` / `成年`；识别不出默认成年），保存后宠物卡 / 小屋 / 详情都按这个档位取素材，
/// **不再拿出生日期重新推**。品种文案仍然不带年龄（如「泰迪犬-灰色」）。
///
/// 机器码与 `codex/api/service_gateway_api.md` 的 `ageStage` 契约一致
/// （`PET_AGE_STAGE_YOUNG` / `PET_AGE_STAGE_ADULT`），这样服务端字段落地后
/// 客户端读写的是同一套值。
enum PetAgeStage {
  young('PET_AGE_STAGE_YOUNG'),
  adult('PET_AGE_STAGE_ADULT');

  const PetAgeStage(this.wireValue);

  /// 建档 / 更新接口的机器码；服务端字段落地后原样上送。
  final String wireValue;

  /// 解析服务端返回的机器码。
  ///
  /// 兼容 `成年` / `年幼` 这类中文历史值（老接口 / 人工回填），但服务端契约只写机器码；
  /// `PET_AGE_STAGE_UNSPECIFIED` / 空串 / 缺失 / 不认识的值一律返回 `null`（未指定），
  /// 不做白名单断言——脏值不能让整条宠物列表解析失败。
  static PetAgeStage? fromWireValue(String? value) {
    return switch (value?.trim()) {
      'PET_AGE_STAGE_YOUNG' || 'YOUNG' || '年幼' => PetAgeStage.young,
      'PET_AGE_STAGE_ADULT' || 'ADULT' || '成年' => PetAgeStage.adult,
      _ => null,
    };
  }

  /// 解析**照片识别**响应里的中文文案（`年幼` / `成年` / `无法判断`）。
  ///
  /// `无法判断` / 缺失返回 `null`；建档页按用户口径默认成年（见
  /// `new_user_pet_creation_flow.dart` 的 `_effectiveAgeStage`）。
  static PetAgeStage? fromRecognition(String? value) {
    return switch (value?.trim()) {
      '年幼' => PetAgeStage.young,
      '成年' => PetAgeStage.adult,
      _ => null,
    };
  }
}
