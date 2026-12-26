import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/profile_providers.dart';
import '../profile/address_book_controller_notifier.dart';
import '../profile/profile_messages.dart';
import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'pet_action_button.dart';
import 'pet_pressable.dart';
import 'pet_switch.dart';
import 'pet_region_picker.dart';
import 'profile_painters.dart';
import 'profile_security_widgets.dart';

import '../theme/pet_typography.dart';

class AddressBookList extends ConsumerWidget {
  const AddressBookList({
    required this.onCreate,
    required this.onEdit,
    required this.onDelete,
    required this.onSetDefault,
    super.key,
  });

  final VoidCallback onCreate;
  final ValueChanged<AddressBookEntry> onEdit;
  final ValueChanged<AddressBookEntry> onDelete;
  final ValueChanged<AddressBookEntry> onSetDefault;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(profileMessagesProvider);
    final entries = ref.watch(addressBookStateProvider).entries;
    if (entries.isEmpty) {
      return ProfileAddressEmptyState(messages: messages, onCreate: onCreate);
    }
    return Column(
      children: [
        for (final entry in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ProfileAddressCard(
              address: entry,
              messages: messages,
              onEdit: () => onEdit(entry),
              onDelete: () => onDelete(entry),
              onSetDefault: entry.isDefault ? null : () => onSetDefault(entry),
            ),
          ),
      ],
    );
  }
}

class ProfileAddressCard extends StatelessWidget {
  const ProfileAddressCard({
    required this.address,
    required this.messages,
    required this.onEdit,
    required this.onDelete,
    this.onSetDefault,
    super.key,
  });

  final AddressBookEntry address;
  final ProfileMessageCatalog messages;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onSetDefault;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey('profile-address-${address.id}'),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 2),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        border: Border.all(color: const Color(0xFFEEE2DC)),
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            offset: Offset(0, 7),
            blurRadius: 16,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${address.name}  ${address.phone}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.body,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
              if (address.tag != null)
                Container(
                  margin: const EdgeInsets.only(left: 8, right: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFEDE7),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    messages.addressTagDisplayName(address.tag!),
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      color: PetColors.coralDeep,
                      fontSize: PetTextSize.micro,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            address.fullAddress,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              color: Color(0xFF75635B),
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              _AddressDefaultControl(
                key: ValueKey('profile-address-default-${address.id}'),
                messages: messages,
                isDefault: address.isDefault,
                onTap: onSetDefault,
              ),
              const Spacer(),
              _AddressCardAction(
                key: ValueKey('profile-address-edit-${address.id}'),
                icon: LucideIcons.pencil,
                label: messages.editLabel,
                onTap: onEdit,
              ),
              _AddressCardAction(
                key: ValueKey('profile-address-delete-${address.id}'),
                icon: LucideIcons.trash2,
                label: messages.deleteLabel,
                onTap: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AddressDefaultControl extends StatelessWidget {
  const _AddressDefaultControl({
    required this.messages,
    required this.isDefault,
    this.onTap,
    super.key,
  });

  final ProfileMessageCatalog messages;
  final bool isDefault;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      onTap: onTap,
      semanticLabel: isDefault
          ? messages.defaultAddressSemantic
          : messages.setDefaultAddressSemantic,
      borderRadius: 8,
      child: SizedBox(
        height: 44,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDefault ? const Color(0xFF4397F7) : Colors.transparent,
                border: Border.all(
                  color: isDefault
                      ? const Color(0xFF4397F7)
                      : const Color(0xFFD6C5BD),
                  width: 1.5,
                ),
              ),
              alignment: Alignment.center,
              child: isDefault
                  ? Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: PetColors.surface,
                        shape: BoxShape.circle,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 6),
            Text(
              isDefault
                  ? messages.defaultAddressLabel
                  : messages.setDefaultAddressLabel,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(
                color: PetColors.textWarmMuted,
                fontSize: PetTextSize.micro,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddressCardAction extends StatelessWidget {
  const _AddressCardAction({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      onTap: onTap,
      semanticLabel: label,
      borderRadius: 8,
      child: SizedBox(
        width: 58,
        height: 44,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ComicIcon(icon, size: 15, color: const Color(0xFF4B5563)),
            const SizedBox(width: 3),
            Text(
              label,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(
                color: Color(0xFF756963),
                fontSize: PetTextSize.micro,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProfileAddressEmptyState extends StatelessWidget {
  const ProfileAddressEmptyState({
    required this.messages,
    required this.onCreate,
    super.key,
  });

  final ProfileMessageCatalog messages;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 56),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [PetColors.surfaceMuted, PetColors.canvas],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            alignment: Alignment.center,
            child: const SizedBox.square(
              dimension: 34,
              child: CustomPaint(painter: AddressPainter()),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            messages.noAddressTitle,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.bodyLarge,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            messages.noAddressCopy,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              color: PetColors.textWarmMuted,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.body,
            ),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: 188,
            height: 48,
            child: PetPrimaryActionButton(
              key: const ValueKey('profile-address-empty-add'),
              label: messages.addAddressButton,
              onTap: onCreate,
              // 几何沿用原值：188×48、字 13 / w800；圆角原来就是
              // PetRadius.control(16)，与共享按钮默认值同档。
              // 原实现是 M3 `FilledButton`，没有按压缩放，反馈沿用
              // [PetPressFeedback.none]。
              height: 48,
              feedback: PetPressFeedback.none,
            ),
          ),
        ],
      ),
    );
  }
}

class AddressEditorCard extends StatefulWidget {
  const AddressEditorCard({
    this.initial,
    this.showTag = true,
    this.requireRegionCodes = false,
    this.messages = const ProfileMessageCatalog.chinese(),
    super.key,
  });

  final AddressBookEntry? initial;

  /// 「我的」页文案目录；默认中文，未接入语言的调用方（擂台领奖）行为不变。
  final ProfileMessageCatalog messages;

  /// 是否展示「地址标签」选择行。
  ///
  /// 「我的 → 收货地址」的本地地址簿有标签概念，保持默认 true；擂台领奖的
  /// 收货地址存在服务端地址表里，契约没有标签字段，传 false 避免出现一个
  /// 存不下来的开关。
  final bool showTag;

  /// 是否要求必须选到三级行政区划编码。
  ///
  /// 服务端地址表把省/市/区编码作为必填列，擂台领奖入口传 true：没选地区
  /// 就直接拦在本地，不让用户提交一次必然 400 的表单。
  final bool requireRegionCodes;

  @override
  AddressEditorCardState createState() => AddressEditorCardState();
}

class AddressEditorCardState extends State<AddressEditorCard> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _detail;
  late String? _tag;
  late bool _isDefault;

  /// 已选地区：展示文本与三级编码。编码为空（本地老数据只存了文本）时
  /// 仍然展示原文，用户重新选一次才会补齐编码。
  late String _region;
  late String _provinceCode;
  late String _cityCode;
  late String _districtCode;

  String? _nameError;
  String? _phoneError;
  String? _regionError;
  String? _detailError;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _name = TextEditingController(text: initial?.name ?? '');
    _phone = TextEditingController(text: initial?.phone ?? '');
    _detail = TextEditingController(text: initial?.detail ?? '');
    _tag = initial?.tag;
    _isDefault = initial?.isDefault ?? false;
    _region = initial?.region ?? '';
    _provinceCode = initial?.provinceCode ?? '';
    _cityCode = initial?.cityCode ?? '';
    _districtCode = initial?.districtCode ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _detail.dispose();
    super.dispose();
  }

  /// 打开省市区三级选择器，选完把地区文本与三级编码一起写入草稿。
  ///
  /// 语言取与本表单同一份目录（`widget.messages.language`），选择器标题与
  /// 省级滚轮名随之切换；`_region` 仍存**落库口径**的中文 `regionText`。
  Future<void> _pickRegion() async {
    final selection = await showPetRegionPicker(
      context,
      provinceCode: _provinceCode,
      cityCode: _cityCode,
      districtCode: _districtCode,
      language: widget.messages.language,
    );
    if (selection == null || !mounted) return;
    setState(() {
      _region = selection.regionText;
      _provinceCode = selection.provinceCode;
      _cityCode = selection.cityCode;
      _districtCode = selection.districtCode;
      _regionError = null;
    });
  }

  AddressBookDraft? save() {
    final name = _name.text.trim();
    final phone = _phone.text.trim();
    final detail = _detail.text.trim();
    final regionMissing = _region.trim().isEmpty;
    // 需要编码的入口（擂台领奖）在地区为空或只有历史文本时都要求重选一次：
    // 服务端不接受缺编码的地址，本地先拦下来。
    final needRegionPick =
        regionMissing || (widget.requireRegionCodes && !_hasRegionCodes);
    setState(() {
      _nameError = name.isEmpty ? widget.messages.recipientRequiredError : null;
      _phoneError = _phoneInvalid(phone)
          ? widget.messages.phoneRequiredError
          : null;
      _regionError = needRegionPick
          ? widget.messages.regionRequiredError
          : null;
      _detailError = detail.isEmpty
          ? widget.messages.detailRequiredError
          : null;
    });
    if (_nameError != null ||
        _phoneError != null ||
        _regionError != null ||
        _detailError != null) {
      return null;
    }
    return AddressBookDraft(
      name: name,
      phone: phone,
      region: _region.trim(),
      detail: detail,
      tag: _tag,
      isDefault: _isDefault,
      provinceCode: _provinceCode,
      cityCode: _cityCode,
      districtCode: _districtCode,
    );
  }

  bool get _hasRegionCodes =>
      _provinceCode.isNotEmpty &&
      _cityCode.isNotEmpty &&
      _districtCode.isNotEmpty;

  bool _phoneInvalid(String phone) {
    if (phone == widget.initial?.phone) return false;
    return !RegExp(r'^1\d{10}$').hasMatch(phone);
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _AddressFieldLabel(messages.recipientLabel),
        const SizedBox(height: 8),
        SizedBox(
          height: 48,
          child: TextField(
            key: const ValueKey('profile-address-name'),
            controller: _name,
            maxLength: 12,
            maxLines: 1,
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
            decoration: profileFieldDecoration(
              hint: messages.recipientHint,
              error: _nameError,
            ),
          ),
        ),
        const SizedBox(height: 16),
        _AddressFieldLabel(messages.phoneLabel),
        const SizedBox(height: 8),
        SizedBox(
          height: 48,
          child: TextField(
            key: const ValueKey('profile-address-phone'),
            controller: _phone,
            keyboardType: TextInputType.phone,
            maxLength: 11,
            maxLines: 1,
            onChanged: (_) {
              if (_phoneError != null) setState(() => _phoneError = null);
            },
            decoration: profileFieldDecoration(
              hint: messages.phoneHint,
              error: _phoneError,
            ),
          ),
        ),
        const SizedBox(height: 16),
        _AddressFieldLabel(messages.regionLabel),
        const SizedBox(height: 8),
        // 只读行 + 省市区三级选择器：服务端地址表按行政区划编码存储，
        // 自由文本既反查不到编码也没法校验，因此这里改成必须选。
        SizedBox(
          height: 48,
          child: PetPressable(
            key: const ValueKey('profile-address-region'),
            borderRadius: 15,
            semanticLabel: _region.isEmpty
                ? messages.regionPickSemantic
                : messages.regionValueSemantic(_region),
            onTap: _pickRegion,
            child: InputDecorator(
              decoration: profileFieldDecoration(
                hint: messages.regionHint,
                error: _regionError,
              ),
              isEmpty: _region.isEmpty,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _region,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.label,
                        height: PetTextHeight.title,
                      ),
                    ),
                  ),
                  const ComicIcon(
                    LucideIcons.chevronRight,
                    size: 18,
                    color: Color(0xFF4B5563),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _AddressFieldLabel(messages.detailAddressLabel),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey('profile-address-detail'),
          controller: _detail,
          maxLength: 60,
          maxLines: 2,
          onChanged: (_) {
            if (_detailError != null) setState(() => _detailError = null);
          },
          decoration: profileFieldDecoration(
            hint: messages.detailAddressHint,
            error: _detailError,
          ),
        ),
        if (widget.showTag) ...[
          const SizedBox(height: 20),
          _AddressFieldLabel(messages.addressTagLabel),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              // 标签**值**保持中文（`addressTagOptions`），只展示英文名。
              for (final tag in addressTagOptions)
                _AddressTagChoice(
                  label: messages.addressTagDisplayName(tag),
                  selected: _tag == tag,
                  onTap: () => setState(() => _tag = _tag == tag ? null : tag),
                ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        Material(
          color: const Color(0xFFFFFFFF),
          shape: RoundedRectangleBorder(
            side: const BorderSide(color: Color(0xFFEEE2DC)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: GestureDetector(
            key: const ValueKey('profile-address-default'),
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _isDefault = !_isDefault),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          messages.setAsDefaultTitle,
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetTextSize.label,
                            height: PetTextHeight.title,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                        Text(
                          messages.setAsDefaultCopy,
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(
                            color: PetColors.textWarmMuted,
                            fontSize: PetTextSize.micro,
                            height: PetTextHeight.title,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  // 2026-10-30 用户口径：全 App 开关统一成 [PetSwitch]（珊瑚渐变 +
                  // 3D 底座 + 红色投影）；原来是 M3 `SwitchListTile`（纯色轨道、
                  // 无投影）。整行仍可点切换。
                  PetSwitch(
                    value: _isDefault,
                    onChanged: (value) => setState(() => _isDefault = value),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AddressFieldLabel extends StatelessWidget {
  const _AddressFieldLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      textScaler: TextScaler.noScaling,
      style: const TextStyle(
        color: PetColors.text,
        fontSize: PetTextSize.caption,
        height: PetTextHeight.title,
        fontWeight: PetTextWeight.heavy,
      ),
    );
  }
}

class _AddressTagChoice extends StatelessWidget {
  const _AddressTagChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      onTap: onTap,
      semanticLabel: label,
      borderRadius: 14,
      child: Container(
        width: 72,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? PetFlatButtons.washFace
              : PetFlatButtons.secondaryFace,
          border: Border.all(
            color: selected
                ? PetFlatButtons.washBorder
                : PetFlatButtons.secondaryBorder,
            width: PetFlatButtons.borderWidth,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            color: selected
                ? PetFlatButtons.washInk
                : PetFlatButtons.secondaryInk,
            fontSize: PetTextSize.caption,
            height: PetTextHeight.title,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ),
    );
  }
}
