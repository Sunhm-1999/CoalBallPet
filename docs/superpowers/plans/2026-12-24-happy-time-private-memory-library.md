# Happy Time Private Memory Library Implementation Plan

> **For agentic workers:** Use the executing-plans workflow. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** Turn Happy Time from an automatic video-maker into a private, Moments-style memory library where device clips and photos are deliberately saved, captioned, and kept independently of the source media's retention window.

**Architecture:** Add a local repository that copies selected media into the app document directory and persists lightweight metadata. A Riverpod notifier owns the saved-memory list; the page combines it with already-persisted legacy memory videos. New pages handle adding, composing, viewing, editing, and deleting a memory. The old compose/BGM/template pipeline is removed from navigation and its dead wiring is removed.

**Tech Stack:** Flutter, Riverpod, `path_provider`, `http`, `video_player`, existing theme tokens and shared video surface.

**Spec:** Confirmed V1 scope from the design conversation (private only; no public feed, discover page, likes, or comments).

## Global Constraints

- Default and only visibility is private. Do not add public/visibility controls.
- A saved memory must survive source clip expiry. Saving must copy media and covers into Happy Time-owned storage rather than keeping expiring source URLs.
- A record has one pet, 1 video or 1-9 photos, and an optional caption (max 200 characters). No title is required.
- Timeline is ordered by the moment's occurrence time, not the later save time.
- Existing generated memory videos must remain visible after the redesign.
- The Happy Time entry must not disappear when the account has no currently connected camera device.
- Do not add tests, a `test/` directory, or run `flutter test` (repository policy). Validate with `dart format` and `flutter analyze`; baseline is one warning and nine infos.

## File Structure

- Create `lib/src/happy_time/happy_time_memory_models.dart`: saved-memory, source media, draft, and timeline-entry models.
- Create `lib/src/happy_time/happy_time_memory_store.dart`: local index and media copy/read/delete.
- Create `lib/src/happy_time/happy_time_memory_notifier.dart`: AsyncNotifier plus providers.
- Create `lib/src/happy_time/happy_time_moment_widgets.dart`: Memories-style feed tile, media grids, shared thumbnail helpers.
- Create `lib/src/happy_time/happy_time_memory_viewer_page.dart`: local/remote video and photo viewer.
- Create `lib/src/happy_time/happy_time_add_page.dart`: source picker for cloud clips and the existing "My Album".
- Create `lib/src/happy_time/happy_time_compose_page.dart`: caption/pet editor and save action.
- Replace `lib/src/happy_time/happy_time_page.dart`: timeline page with date filter, add action, legacy handling, edit/delete.
- Rewrite `lib/src/happy_time/happy_time_models.dart`, `happy_time_messages.dart`, `happy_time_api.dart`, and `happy_time_repository.dart` to remove the auto-compose contract and retain source/legacy data only.
- Modify `lib/src/happy_time/happy_time_widgets.dart` to keep only the image/play-mark helpers still used.
- Modify `lib/src/pages/home_happy_time_page.dart`, `lib/src/pages/home_page.dart`, `lib/src/app.dart`, `lib/src/home/home_messages.dart`, and `lib/src/widgets/home_dashboard.dart` for the always-available entry and new copy.
- Modify `lib/src/app/providers/app_providers.dart`, `lib/src/app/providers/infrastructure_providers.dart`, and `lib/main.dart` to remove compose-only providers and keep the source repository.
- Delete compose-only happy-time files after reference checks pass.

## Task 1: Add local memory storage

**Interfaces:**
- `HappyTimeMemoryStore.load() -> Future<List<HappyTimeMemory>>`
- `HappyTimeMemoryStore.save(HappyTimeMemoryDraft draft) -> Future<HappyTimeMemory?>`
- `HappyTimeMemoryStore.updateCaption(String id, String caption) -> Future<bool>`
- `HappyTimeMemoryStore.delete(String id) -> Future<bool>`

- [x] Define models for one pet/one record, 1-9 photo or single-video media, optional caption, occurrence/save times, device name, and copied file paths.
- [x] Define source options covering local album files, bundled assets, remote URLs, and video covers.
- [x] Persist index JSON and copied files under an app-owned `furball_happy_time_memories/` directory; load relative paths on restart.
- [x] Copy/download every media file and video cover at save time; clean up and return `null` on failure; remove a record and its files only after user confirmation.
- [x] Add providers for the store and `AsyncNotifier<List<HappyTimeMemory>>`.

## Task 2: Build the Memories-style private timeline

**Interfaces:**
- `HappyTimePage` still accepts pets and the existing `HappyTimeRepository?` source repository.
- Date filter is page-local. Tapping a record opens the viewer; local records expose caption edit and delete.

- [x] Replace the page with a compact topbar, white content area, square pet avatar, blue pet name, caption, media, and time/source footer using `PetDiaryMomentsStyle` tokens.
- [x] Render one video or 1-9 photo tiles; show video play overlay and duration; use empty/loading/error states.
- [x] Merge local records with legacy videos by occurrence time; label legacy entries and filter both by chosen date.
- [x] Keep a fixed "记下这一刻" action and a small private-only hint.
- [x] Reuse the existing calendar sheet; add a clear-date control and no-device empty-state behavior.

## Task 3: Add source picker and composer

- [x] Source picker offers "云回看" videos from `HappyTimeRepository.getLibrary` and "我的相册" media from `AlbumRepository`; show loading, empty, and retry states.
- [x] Allow selecting one video or up to nine photos; show selection order and clear feedback.
- [x] Composer previews the selection, accepts optional 200-character text, selects one pet, and shows occurrence time/source.
- [x] Saving copies media and returns to the timeline; show success/failure feedback and prevent duplicate submissions.
- [x] View page handles local video/photo and legacy network video; edit caption/delete local records via the feed menu.

## Task 4: Rewire entry and remove compose-only flow

- [x] Remove old cloud-playback gating from the home Happy Time card and route; card always opens the library.
- [x] Update home copy from "automatic creating" to "keep the moments you choose".
- [x] Delete unused compose files, BGM/template APIs/models/providers, and main overrides only after `rg` and analyzer show no references.
- [x] Preserve legacy memory-video list API and viewing.

## Task 5: Verify

- [x] Run `dart format` on every changed Dart file.
- [x] Run `flutter analyze --no-pub`; compare to baseline: no new warnings/errors.
- [x] Check no public feed, likes, comments, or compose/BGM/template entry remains.
- [x] Check saved records from both source tabs; verify local files survive source deletion and legacy entries still display.
- [x] Report files changed, validation output, and that no device/simulator run was performed if applicable.

## Review Focus

- Source file missing or expired during save: save fails cleanly, no caption-only half record.
- App restart: index restores relative paths and records remain visible.
- No camera device but saved memories exist: library entry and data remain accessible.
- Multiple photos and long captions: 320-wide layout does not overflow.
- Deleting a local record: index and copied files are both removed; legacy server records are never deleted by local action.

## Execution Record

- The workspace is not a Git checkout, so the branch/commit workflow was unavailable.
- Repository policy forbids adding or running tests; no tests were created or run.
- `flutter analyze --no-pub` finishes with the same 10 pre-existing issues as the baseline: one warning and nine infos, no new issues.
- `flutter build macos --debug --no-pub` succeeds.
- A device/simulator UI run was not completed; the desktop computer-use permission prompt timed out.
