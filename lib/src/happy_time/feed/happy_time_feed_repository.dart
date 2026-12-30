import '../../theme/pet_tokens.dart';
import '../happy_time_memory_models.dart';
import '../happy_time_models.dart';
import 'happy_time_feed_models.dart';

/// 快乐时光详情页的展示数据入口。
///
/// 当前没有后端契约，[MockHappyTimeFeedRepository] 按页面展示需要提供假数据；
/// 后续接入真实接口时替换这个实现即可，页面无需改动。
abstract interface class HappyTimeFeedRepository {
  Future<HappyTimeFeed> fetchFeed();

  Future<HappyTimeFeed> publishText({
    required String petId,
    required String caption,
  });

  Future<HappyTimeFeed> publishMedia(HappyTimeMemoryDraft draft);

  Future<HappyTimeFeed?> updateCaption({
    required String entryId,
    required String caption,
  });

  Future<HappyTimeFeed?> deleteEntry(String entryId);
}

/// 仅用于当前界面展示的内存假接口。
final class MockHappyTimeFeedRepository implements HappyTimeFeedRepository {
  MockHappyTimeFeedRepository({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    _pets = <HappyTimePetOption>[
      HappyTimePetOption(
        id: 'mock-pet-orange',
        name: '橘子',
        imageAsset: PetAssets.homeHappyTimeCatPhotos[0],
      ),
      HappyTimePetOption(
        id: 'mock-pet-rice',
        name: '糯米',
        imageAsset: PetAssets.homeHappyTimeDogPhotos[1],
      ),
    ];
    _seed(_clock());
  }

  final DateTime Function() _clock;
  late final List<HappyTimePetOption> _pets;
  final List<HappyTimeTimelineEntry> _entries = <HappyTimeTimelineEntry>[];
  int _nextEntryNumber = 1;

  @override
  Future<HappyTimeFeed> fetchFeed() async => _snapshot();

  @override
  Future<HappyTimeFeed> publishText({
    required String petId,
    required String caption,
  }) async {
    final pet = _findPet(petId);
    if (pet == null) {
      throw StateError('Unknown Happy Time pet: $petId');
    }
    final text = caption.trim();
    if (text.isEmpty) {
      throw ArgumentError.value(caption, 'caption', 'Text cannot be empty.');
    }
    final now = _clock();
    _entries.add(
      HappyTimeTimelineEntry(
        id: _newEntryId(),
        isLegacy: false,
        petId: pet.id,
        petName: pet.name,
        petImageAsset: pet.imageAsset,
        petImageUrl: pet.imageUrl,
        caption: text,
        occurredAt: now,
        savedAt: now,
        deviceName: '',
        media: const <HappyTimeTimelineMedia>[],
      ),
    );
    _sortEntries();
    return _snapshot();
  }

  @override
  Future<HappyTimeFeed> publishMedia(HappyTimeMemoryDraft draft) async {
    final now = _clock();
    final id = _newEntryId();
    final media = <HappyTimeTimelineMedia>[
      for (var index = 0; index < draft.media.length; index++)
        HappyTimeTimelineMedia(
          id: '$id-media-$index',
          kind: draft.media[index].kind,
          localPath: draft.media[index].localPath ?? '',
          assetPath: draft.media[index].assetPath ?? '',
          remoteUrl: draft.media[index].remoteUrl ?? '',
          coverLocalPath: draft.media[index].thumbnailLocalPath ?? '',
          coverUrl: draft.media[index].thumbnailUrl ?? '',
          coverAsset: draft.media[index].thumbnailAssetPath ?? '',
          durationMs: draft.media[index].durationMs,
        ),
    ];
    _entries.add(
      HappyTimeTimelineEntry(
        id: id,
        isLegacy: false,
        petId: draft.petId,
        petName: draft.petName,
        petImageAsset: draft.petImageAsset,
        caption: draft.caption.trim(),
        occurredAt: draft.occurredAt,
        savedAt: now,
        deviceName: draft.deviceName,
        media: media,
      ),
    );
    _sortEntries();
    return _snapshot();
  }

  @override
  Future<HappyTimeFeed?> updateCaption({
    required String entryId,
    required String caption,
  }) async {
    final index = _entries.indexWhere((entry) => entry.id == entryId);
    if (index < 0) return null;
    final current = _entries[index];
    _entries[index] = HappyTimeTimelineEntry(
      id: current.id,
      isLegacy: current.isLegacy,
      petId: current.petId,
      petName: current.petName,
      petImageAsset: current.petImageAsset,
      petImageUrl: current.petImageUrl,
      caption: caption.trim(),
      occurredAt: current.occurredAt,
      savedAt: current.savedAt,
      deviceName: current.deviceName,
      media: current.media,
      localMemoryId: current.localMemoryId,
      legacyVideoId: current.legacyVideoId,
    );
    return _snapshot();
  }

  @override
  Future<HappyTimeFeed?> deleteEntry(String entryId) async {
    final before = _entries.length;
    _entries.removeWhere((entry) => entry.id == entryId);
    if (_entries.length == before) return null;
    return _snapshot();
  }

  HappyTimePetOption? _findPet(String petId) {
    for (final pet in _pets) {
      if (pet.id == petId) return pet;
    }
    return null;
  }

  String _newEntryId() => 'mock-entry-${_nextEntryNumber++}';

  HappyTimeFeed _snapshot() => HappyTimeFeed(
    cover: const HappyTimeFeedImage(
      assetPath: HappyTimeMomentsStyle.coverPlaceholderAsset,
    ),
    pets: _pets,
    entries: _entries,
  );

  void _seed(DateTime now) {
    _nextEntryNumber = 1;
    _entries
      ..clear()
      ..addAll(<HappyTimeTimelineEntry>[
        HappyTimeTimelineEntry(
          id: _newEntryId(),
          isLegacy: false,
          petId: _pets[0].id,
          petName: _pets[0].name,
          petImageAsset: _pets[0].imageAsset,
          caption: '午后晒着太阳，睡得连胡须都放松了。',
          occurredAt: now.subtract(const Duration(hours: 1, minutes: 18)),
          deviceName: '',
          media: <HappyTimeTimelineMedia>[
            HappyTimeTimelineMedia(
              id: 'mock-cat-nap-0',
              kind: HappyTimeMemoryMediaKind.photo,
              localPath: '',
              assetPath: PetAssets.homeHappyTimeCatPhotos[1],
            ),
            HappyTimeTimelineMedia(
              id: 'mock-cat-nap-1',
              kind: HappyTimeMemoryMediaKind.photo,
              localPath: '',
              assetPath: PetAssets.homeHappyTimeCatPhotos[2],
            ),
          ],
        ),
        HappyTimeTimelineEntry(
          id: _newEntryId(),
          isLegacy: false,
          petId: _pets[1].id,
          petName: _pets[1].name,
          petImageAsset: _pets[1].imageAsset,
          caption: '傍晚的风刚好，带糯米去公园撒个欢。',
          occurredAt: now.subtract(const Duration(hours: 3, minutes: 42)),
          deviceName: '',
          media: const <HappyTimeTimelineMedia>[
            HappyTimeTimelineMedia(
              id: 'mock-dog-walk-0',
              kind: HappyTimeMemoryMediaKind.video,
              localPath: '',
              assetPath: PetAssets.happyTimeVirtualDemoParkWalkVideo,
              coverAsset: 'assets/pet_app/home-happy-time-dog-2.png',
              durationMs: 15072,
            ),
          ],
        ),
        HappyTimeTimelineEntry(
          id: _newEntryId(),
          isLegacy: false,
          petId: _pets[1].id,
          petName: _pets[1].name,
          petImageAsset: _pets[1].imageAsset,
          caption: '周末草地打卡，跑起来连耳朵都在开心。',
          occurredAt: now.subtract(const Duration(days: 1, hours: 2)),
          deviceName: '',
          media: <HappyTimeTimelineMedia>[
            HappyTimeTimelineMedia(
              id: 'mock-dog-grass-0',
              kind: HappyTimeMemoryMediaKind.photo,
              localPath: '',
              assetPath: PetAssets.homeHappyTimeDogPhotos[0],
            ),
            HappyTimeTimelineMedia(
              id: 'mock-dog-grass-1',
              kind: HappyTimeMemoryMediaKind.photo,
              localPath: '',
              assetPath: PetAssets.homeHappyTimeDogPhotos[1],
            ),
            HappyTimeTimelineMedia(
              id: 'mock-dog-grass-2',
              kind: HappyTimeMemoryMediaKind.photo,
              localPath: '',
              assetPath: PetAssets.homeHappyTimeDogPhotos[2],
            ),
          ],
        ),
      ]);
    _sortEntries();
  }

  void _sortEntries() {
    _entries.sort((a, b) {
      final byOccurredAt = b.occurredAt.compareTo(a.occurredAt);
      if (byOccurredAt != 0) return byOccurredAt;
      return (b.savedAt ?? b.occurredAt).compareTo(a.savedAt ?? a.occurredAt);
    });
  }
}
