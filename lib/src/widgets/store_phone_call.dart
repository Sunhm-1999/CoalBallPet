import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'furball_toast.dart';

/// 门店拨号：只负责「把号码交给系统拨号盘」，不弹任何确认框。
///
/// 用户口径 2026-09-22（门店电话预约流程重做）：拨号前的确认改成**门店弹层内的
/// 内联确认**（按钮就地变成「拨打 xxx」+「取消」），不再叠一层系统弹窗。这样弹层
/// 全程不关：用户取消后还停在原处，打完电话回来也还在这家店的弹层上，可以接着
/// 记下到店时间（见 `pages/store_task_common.dart` 的三步流程）。
///
/// 返回是否成功拉起拨号盘（拉起成功不代表通话发生、更不代表预约成功）；
/// 失败时给出 [failedMessage] 提示。号码去掉空白后为空时不动作。
Future<bool> openStoreDialer(
  BuildContext context, {
  required String phone,
  required String failedMessage,
}) async {
  final number = dialableStorePhone(phone);
  if (number.isEmpty || !context.mounted) return false;
  var opened = false;
  try {
    opened = await launchUrl(Uri(scheme: 'tel', path: number));
  } on Object {
    opened = false;
  }
  if (!opened && context.mounted) {
    showFurballToast(context, message: failedMessage);
  }
  return opened;
}

/// 拨号盘只认去掉空白的号码（门店数据里常见 `025-0000 0000` 这类写法）。
String dialableStorePhone(String phone) => phone.replaceAll(RegExp(r'\s'), '');
