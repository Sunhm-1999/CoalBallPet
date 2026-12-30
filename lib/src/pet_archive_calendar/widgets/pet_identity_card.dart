import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../home/home_models.dart';
import '../../theme/pet_archive_calendar_tokens.dart';
import '../../theme/pet_tokens.dart';
import '../../widgets/pet_avatar_image.dart';
import '../../widgets/pet_pressable.dart';
import '../care_archive_messages.dart';
import '../care_archive_models.dart';
import 'care_page_widgets.dart';

/// 「宠物身份证」卡面：浅色证件纸纹 + 圆头像 + 核心身份字段 + 签发日期。
///
/// 档案总览与身份证详情共用这一份卡面。总览传入 [onOpenDetails] 时整张卡可点；
/// 详情页不传时只展示。签发日期取宠物档案的创建日期，缺失时如实显示未填写。
class PetIdentityCard extends StatelessWidget {
  const PetIdentityCard({
    required this.pet,
    required this.messages,
    required this.neuter,
    required this.today,
    this.onOpenDetails,
    this.avatarPreview,
    super.key,
  });

  final HomePet pet;
  final PetArchiveCalendarMessages messages;
  final PetNeuterInfo neuter;
  final DateTime today;

  /// 不传时卡面只读；传了以后整张卡成为进入完整身份证的按钮。
  final VoidCallback? onOpenDetails;

  /// 刚选好的本地头像字节（「继续完善」成功页用）；有值时优先于网络头像，
  /// 与服务端回传的新头像 URL 未到位前的临时展示对齐。
  final Uint8List? avatarPreview;

  String get _ageLabel {
    final fromBirthday = messages.ageLabel(pet.birthDate, today);
    if (fromBirthday.isNotEmpty) return fromBirthday;
    final months = pet.ageMonths;
    if (months != null) return messages.ageMonthsLabel(months);
    final years = pet.ageYears;
    return years == null ? messages.notFilled : messages.ageYearsLabel(years);
  }

  String get _breedLabel {
    final breed = pet.breed?.trim() ?? '';
    if (breed.isNotEmpty) return breed;
    final species = careSpeciesLabel(pet.species);
    return species == HomePetSpeciesLabel.unknown
        ? messages.notFilled
        : messages.speciesLabel(species);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final cardWidth = constraints.maxWidth;
        final cardMinHeight =
            cardWidth / PetArchiveVisuals.identityCardAspectRatio;
        final Widget card = SizedBox(
          width: cardWidth,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: cardMinHeight),
            child: DecoratedBox(
              decoration: PetArchiveVisuals.identityCardDecoration(),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(PetRadius.card),
                child: Stack(
                  fit: StackFit.passthrough,
                  children: <Widget>[
                    const Positioned.fill(
                      child: ExcludeSemantics(
                        child: CustomPaint(
                          painter: _IdentityGuillochePainter(),
                        ),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                PetArchiveVisuals.identityCardPadding,
                                PetArchiveVisuals.identityCardTopPadding,
                                PetArchiveVisuals.identityCardPadding,
                                0,
                              ),
                              child: Text(
                                messages.identityTitle,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                style: PetArchiveVisuals.identityTitleStyle,
                              ),
                            ),
                            const SizedBox(
                              height: PetArchiveVisuals.identityHeaderBodyGap,
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal:
                                    PetArchiveVisuals.identityCardPadding,
                              ),
                              child: _IdentityCardBody(
                                pet: pet,
                                messages: messages,
                                neuter: neuter,
                                ageLabel: _ageLabel,
                                breedLabel: _breedLabel,
                                avatarPreview: avatarPreview,
                              ),
                            ),
                          ],
                        ),
                        _IdentityFooter(
                          messages: messages,
                          issueDate: pet.createdAt,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        if (onOpenDetails == null) return card;
        return PetPressable(
          onTap: onOpenDetails,
          semanticLabel: messages.identityCardSemantic,
          borderRadius: PetRadius.card,
          clip: false,
          child: card,
        );
      },
    );
  }
}

class _IdentityCardBody extends StatelessWidget {
  const _IdentityCardBody({
    required this.pet,
    required this.messages,
    required this.neuter,
    required this.ageLabel,
    required this.breedLabel,
    required this.avatarPreview,
  });

  final HomePet pet;
  final PetArchiveCalendarMessages messages;
  final PetNeuterInfo neuter;
  final String ageLabel;
  final String breedLabel;
  final Uint8List? avatarPreview;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final compact =
            constraints.maxWidth < PetArchiveVisuals.identityCompactBreakpoint;
        final avatarSize = compact
            ? PetArchiveVisuals.identityAvatarCompact
            : constraints.maxWidth >=
                  PetArchiveVisuals.identityAvatarWideBreakpoint
            ? PetArchiveVisuals.identityAvatarWide
            : PetArchiveVisuals.identityAvatar;
        final avatar = _IdentityAvatar(
          pet: pet,
          size: avatarSize,
          avatarPreview: avatarPreview,
        );
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        final fieldsSingleColumn =
            textScale > PetArchiveVisuals.identityFieldTextScaleBreakpoint &&
            constraints.maxWidth <
                PetArchiveVisuals.identityFieldSingleColumnMaxWidth;
        final sexLabel = careSexLabel(pet.sex, messages);
        final neuterLabel = messages.neuterStatusLabel(neuter.status);
        final details = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _IdentityField(
              label: messages.identityNameFieldLabel,
              semanticLabel: messages.fieldSemantic(
                messages.identityNameLabel,
                pet.name,
              ),
              value: pet.name,
              valueStyle: PetArchiveVisuals.identityNameValueStyle,
            ),
            const SizedBox(height: PetArchiveVisuals.identityFieldGap),
            _IdentityFieldGrid(
              singleColumn: fieldsSingleColumn,
              fields: <_IdentityFieldData>[
                _IdentityFieldData(
                  label: messages.identityBreedFieldLabel,
                  semanticLabel: messages.fieldSemantic(
                    messages.identityBreedLabel,
                    breedLabel,
                  ),
                  value: breedLabel,
                ),
                _IdentityFieldData(
                  label: messages.identityAgeFieldLabel,
                  semanticLabel: messages.fieldSemantic(
                    messages.identityAgeLabel,
                    ageLabel,
                  ),
                  value: ageLabel,
                ),
                _IdentityFieldData(
                  label: messages.identitySexFieldLabel,
                  semanticLabel: messages.fieldSemantic(
                    messages.identitySexLabel,
                    sexLabel,
                  ),
                  value: sexLabel,
                ),
                _IdentityFieldData(
                  label: messages.identityNeuterFieldLabel,
                  semanticLabel: messages.fieldSemantic(
                    messages.identityNeuterLabel,
                    neuterLabel,
                  ),
                  value: neuterLabel,
                ),
              ],
            ),
          ],
        );

        if (compact) {
          return Column(
            children: <Widget>[
              avatar,
              const SizedBox(height: PetArchiveVisuals.identityFieldGap),
              details,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            avatar,
            const SizedBox(width: PetArchiveVisuals.identityFieldColumnGap),
            Expanded(child: details),
          ],
        );
      },
    );
  }
}

class _IdentityAvatar extends StatelessWidget {
  const _IdentityAvatar({
    required this.pet,
    required this.size,
    required this.avatarPreview,
  });

  final HomePet pet;
  final double size;
  final Uint8List? avatarPreview;

  @override
  Widget build(BuildContext context) {
    final Widget image;
    final preview = avatarPreview;
    if (preview != null) {
      image = Image.memory(
        preview,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        cacheWidth: (size * 2).round(),
        gaplessPlayback: true,
      );
    } else if (pet.species == HomePetSpecies.unknown) {
      image = ColoredBox(
        color: PetArchiveVisuals.weightSoft,
        child: Center(
          child: Icon(
            LucideIcons.pawPrint,
            size: size * 0.46,
            color: PetArchiveVisuals.identityBrandInk,
          ),
        ),
      );
    } else {
      image = PetAvatarImage(
        imageKey: ValueKey<String>('pet-identity-avatar-${pet.petId}'),
        asset: carePetAvatarAsset(pet),
        networkUrl: pet.avatarUrl,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        decodeWidth: (size * 2).round(),
      );
    }
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(PetArchiveVisuals.identityAvatarBorder),
        decoration: PetArchiveVisuals.identityAvatarDecoration(),
        child: ClipOval(child: image),
      ),
    );
  }
}

class _IdentityFieldData {
  const _IdentityFieldData({
    required this.label,
    required this.value,
    required this.semanticLabel,
  });

  final String label;
  final String value;
  final String semanticLabel;
}

class _IdentityFieldGrid extends StatelessWidget {
  const _IdentityFieldGrid({required this.fields, required this.singleColumn});

  final List<_IdentityFieldData> fields;
  final bool singleColumn;

  @override
  Widget build(BuildContext context) {
    Widget cell(_IdentityFieldData field, {required int flex}) {
      return Expanded(
        flex: flex,
        child: _IdentityField(
          label: field.label,
          value: field.value,
          semanticLabel: field.semanticLabel,
        ),
      );
    }

    if (singleColumn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (var index = 0; index < fields.length; index++) ...<Widget>[
            if (index > 0)
              const SizedBox(height: PetArchiveVisuals.identityFieldGap),
            _IdentityField(
              label: fields[index].label,
              value: fields[index].value,
              semanticLabel: fields[index].semanticLabel,
            ),
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            cell(fields[0], flex: 3),
            const SizedBox(width: PetArchiveVisuals.identityFieldColumnGap),
            cell(fields[1], flex: 2),
          ],
        ),
        const SizedBox(height: PetArchiveVisuals.identityFieldGap),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            cell(fields[2], flex: 3),
            const SizedBox(width: PetArchiveVisuals.identityFieldColumnGap),
            cell(fields[3], flex: 2),
          ],
        ),
      ],
    );
  }
}

class _IdentityField extends StatelessWidget {
  const _IdentityField({
    required this.label,
    required this.value,
    required this.semanticLabel,
    this.valueStyle = PetArchiveVisuals.identityFieldValueStyle,
  });

  final String label;
  final String value;
  final String semanticLabel;
  final TextStyle valueStyle;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: PetArchiveVisuals.identityFieldLabelStyle,
          ),
          const SizedBox(height: PetArchiveVisuals.identityLabelValueGap),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: valueStyle,
          ),
        ],
      ),
    );
  }
}

class _IdentityFooter extends StatelessWidget {
  const _IdentityFooter({required this.messages, required this.issueDate});

  final PetArchiveCalendarMessages messages;
  final DateTime? issueDate;

  @override
  Widget build(BuildContext context) {
    final issueDateCode = messages.identityIssueDateCode(issueDate);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        PetArchiveVisuals.identityCardPadding,
        PetArchiveVisuals.identityFooterTopGap,
        PetArchiveVisuals.identityCardPadding,
        PetArchiveVisuals.identityCardPadding,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          _IdentityBrand(messages: messages),
          const SizedBox(width: PetSpacing.s2),
          Expanded(
            child: Align(
              alignment: Alignment.bottomRight,
              child: Semantics(
                container: true,
                label: messages.fieldSemantic(
                  messages.identityIssueDateSemanticLabel,
                  issueDateCode,
                ),
                excludeSemantics: true,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: PetSpacing.s2,
                  runSpacing: PetArchiveVisuals.identityLabelValueGap,
                  children: <Widget>[
                    Text(
                      messages.identityIssueDateLabel,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: PetArchiveVisuals.identityFieldLabelStyle,
                    ),
                    Text(
                      issueDateCode,
                      textAlign: TextAlign.end,
                      style: PetArchiveCalendarStyle.identityIssueDateStyle,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IdentityBrand extends StatelessWidget {
  const _IdentityBrand({required this.messages});

  final PetArchiveCalendarMessages messages;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ClipOval(
          child: SizedBox.square(
            dimension: PetArchiveVisuals.identityBrandBadge,
            child: Image.asset(
              PetAssets.meiqiuMark,
              fit: BoxFit.cover,
              cacheWidth: PetArchiveVisuals.identityBrandCacheWidth,
              excludeFromSemantics: true,
            ),
          ),
        ),
        const SizedBox(width: PetSpacing.s1),
        Text(
          messages.identityBrandName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: PetArchiveVisuals.identityBrandNameStyle,
        ),
      ],
    );
  }
}

/// 证件底纹：四组极淡的同心等高线，仿纸质身份证的防伪底线。
///
/// 纹样只画在卡面装饰层、不参与语义。用多组细线替代少量粗圈，单线透明度
/// 压到 8.5%，既保留印刷底纹的密度，也不干扰叠在上面的深色文字。
class _IdentityGuillochePainter extends CustomPainter {
  const _IdentityGuillochePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final blue = Paint()
      ..color = PetArchiveVisuals.identityPatternBlue.withValues(
        alpha: PetArchiveVisuals.identityPatternOpacity,
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = PetArchiveVisuals.identityPatternLineWidth;
    final rose = Paint()
      ..color = PetArchiveVisuals.identityPatternRose.withValues(
        alpha: PetArchiveVisuals.identityPatternOpacity,
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = PetArchiveVisuals.identityPatternLineWidth;

    _drawContour(
      canvas,
      center: Offset(size.width * -0.02, size.height * 0.18),
      radiusX: size.width * 0.31,
      radiusY: size.height * 0.54,
      rotation: -0.18,
      rings: 14,
      phase: 0.3,
      paint: rose,
    );
    _drawContour(
      canvas,
      center: Offset(size.width * 1.03, size.height * -0.02),
      radiusX: size.width * 0.41,
      radiusY: size.height * 0.64,
      paint: blue,
      rotation: -0.28,
      rings: 16,
      phase: 1.2,
    );
    _drawContour(
      canvas,
      center: Offset(size.width * -0.05, size.height * 1.06),
      radiusX: size.width * 0.34,
      radiusY: size.height * 0.42,
      paint: rose,
      rotation: 0.25,
      rings: 15,
      phase: 2.1,
    );
    _drawContour(
      canvas,
      center: Offset(size.width * 1.05, size.height * 1.02),
      radiusX: size.width * 0.25,
      radiusY: size.height * 0.42,
      paint: blue,
      rotation: -0.35,
      rings: 14,
      phase: 3.4,
    );
  }

  void _drawContour(
    Canvas canvas, {
    required Offset center,
    required double radiusX,
    required double radiusY,
    required Paint paint,
    required double rotation,
    required int rings,
    required double phase,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    const samples = PetArchiveVisuals.identityPatternSamples;
    for (var ring = 0; ring < rings; ring++) {
      final scale = 0.32 + ring * (0.86 / (rings - 1));
      final path = Path();
      for (var index = 0; index <= samples; index++) {
        final angle = index / samples * math.pi * 2;
        final ringPhase = phase + ring * 0.37;
        final wobble =
            1 +
            0.045 * math.sin(3 * angle + ringPhase) +
            0.02 * math.sin(5 * angle - ringPhase * 0.67) +
            0.01 * math.sin(7 * angle + phase);
        final dx = math.cos(angle) * radiusX * scale * wobble;
        final dy = math.sin(angle) * radiusY * scale * wobble;
        if (index == 0) {
          path.moveTo(dx, dy);
        } else {
          path.lineTo(dx, dy);
        }
      }
      path.close();
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _IdentityGuillochePainter oldDelegate) => false;
}
