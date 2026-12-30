import 'package:flutter/material.dart';

import '../app/providers/profile_providers.dart';
import '../config/app_config.dart';
import '../home/home_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/profile_legal_document_widgets.dart';

/// App 内置的《用户协议》/《隐私政策》全文页。
///
/// 正文来自 [ProfileLegalDocumentBody]：以南京煤球科技有限公司为运营主体，
/// 不再打开旧域名上的线上 H5。
class ClientLegalDocumentPage extends StatelessWidget {
  const ClientLegalDocumentPage({
    required this.document,
    required this.title,
    required this.language,
    super.key,
  });

  final ProfileLegalDocument document;
  final String title;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return HomeDetailFrame(
      title: title,
      messages: HomeMessageCatalog(language),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          PetSpacing.s5,
          PetSpacing.s2,
          PetSpacing.s5,
          34 + safeBottom,
        ),
        child: ProfileLegalDocumentBody(
          userAgreement: document == ProfileLegalDocument.userAgreement,
          language: language,
        ),
      ),
    );
  }
}

/// 打开 App 内置的《用户协议》/《隐私政策》全文页。
Future<void> openClientLegalDocument(
  BuildContext context, {
  required bool userAgreement,
  required String title,
  required AppLanguage language,
}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => ClientLegalDocumentPage(
        document: userAgreement
            ? ProfileLegalDocument.userAgreement
            : ProfileLegalDocument.privacyPolicy,
        title: title,
        language: language,
      ),
    ),
  );
}
