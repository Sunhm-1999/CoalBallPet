import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/auth_models.dart';
import '../../data/pet_demo_data.dart';
import '../../orders/orders_models.dart';
import '../../profile/address_book_controller_notifier.dart';
import 'session_providers.dart';

enum ProfileLegalDocument { userAgreement, privacyPolicy }

final class ProfileSnapshot {
  const ProfileSnapshot({
    this.userProfile,
    this.walletSummary,
    this.membershipCenter,
    this.membershipSchedule,
  });

  final UserProfile? userProfile;
  final OrdersWalletSummary? walletSummary;
  final OrdersMembershipCenter? membershipCenter;
  final OrdersMembershipSchedule? membershipSchedule;

  static const empty = ProfileSnapshot();
}

final class ProfileSnapshotNotifier extends Notifier<ProfileSnapshot> {
  @override
  ProfileSnapshot build() => ProfileSnapshot.empty;

  bool get isActive => ref.mounted;

  void updateUserProfile(UserProfile profile) {
    state = ProfileSnapshot(
      userProfile: profile,
      walletSummary: state.walletSummary,
      membershipCenter: state.membershipCenter,
      membershipSchedule: state.membershipSchedule,
    );
  }

  void updateWalletSummary(OrdersWalletSummary summary) {
    state = ProfileSnapshot(
      userProfile: state.userProfile,
      walletSummary: summary,
      membershipCenter: state.membershipCenter,
      membershipSchedule: state.membershipSchedule,
    );
  }

  void updateMembership({
    required OrdersMembershipCenter center,
    OrdersMembershipSchedule? schedule,
  }) {
    state = ProfileSnapshot(
      userProfile: state.userProfile,
      walletSummary: state.walletSummary,
      membershipCenter: center,
      membershipSchedule: schedule,
    );
  }

  void clear() {
    state = ProfileSnapshot.empty;
  }

  /// 删除宠物成功后，清掉本地资料快照里仍指向它的 `currentPetId`
  /// （与 [SessionNotifier.clearCurrentPet] 同一口径，见
  /// `userProfileWithoutCurrentPet`）。
  void clearCurrentPet(String petId) {
    final id = petId.trim();
    final profile = state.userProfile;
    if (id.isEmpty || profile == null || profile.currentPetId != id) return;
    state = ProfileSnapshot(
      userProfile: userProfileWithoutCurrentPet(profile),
      walletSummary: state.walletSummary,
      membershipCenter: state.membershipCenter,
      membershipSchedule: state.membershipSchedule,
    );
  }
}

final profileSnapshotStateProvider =
    NotifierProvider<ProfileSnapshotNotifier, ProfileSnapshot>(
      ProfileSnapshotNotifier.new,
    );

final resolvedUserProfileProvider = Provider<UserProfile?>((ref) {
  final snapshot = ref.watch(profileSnapshotStateProvider).userProfile;
  return snapshot ?? ref.watch(sessionStateProvider).profile;
});

/// Test/preview injection for the profile pet list.
final profilePetsProvider = Provider<List<PetDemoProfile>?>((ref) => null);

class ProfileSelectedPetNotifier extends Notifier<PetDemoProfile?> {
  @override
  PetDemoProfile? build() => null;

  void set(PetDemoProfile? pet) {
    state = pet;
  }
}

/// One-shot selected pet for profile pages opened from another main tab.
final profileSelectedPetProvider =
    NotifierProvider<ProfileSelectedPetNotifier, PetDemoProfile?>(
      ProfileSelectedPetNotifier.new,
    );

class ProfileInitialLegalDocumentNotifier
    extends Notifier<ProfileLegalDocument?> {
  @override
  ProfileLegalDocument? build() => null;

  void set(ProfileLegalDocument? document) {
    state = document;
  }
}

/// Initial legal document surface for the profile page.
final profileInitialLegalDocumentProvider =
    NotifierProvider<
      ProfileInitialLegalDocumentNotifier,
      ProfileLegalDocument?
    >(ProfileInitialLegalDocumentNotifier.new);

/// Shared receiving address book used by profile management and shop checkout.
final addressBookStateProvider =
    NotifierProvider<AddressBookControllerNotifier, AddressBookState>(
      AddressBookControllerNotifier.new,
    );
