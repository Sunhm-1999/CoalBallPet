import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../commerce/pet_commerce_messages.dart';
import 'app_providers.dart';

/// 「已购权益」页的文案目录。
final petCommerceMessagesProvider = Provider<PetCommerceMessageCatalog>(
  (ref) => PetCommerceMessageCatalog(ref.watch(appConfigProvider).language),
);
