# 图片图标替换为标准图标对照

> 规则：优先使用 `flutter_miuix`（`MiuixIcons.os4.*`），没有对应图标时使用 `LucideIcons` / Material 图标。  
> 共删除 161 个位图图标资源；`PetStickerIcon`、`FurballIcon` 两个只负责显示图片图标的组件一并删除。

## 可见界面的替换

| 场景 | 原图片图标 | 新标准图标 | 涉及文件 |
| --- | --- | --- | --- |
| 设备卡片右上角设置 | `settings-gear.png` | `LucideIcons.settings` | `devices_main_widgets.dart` |
| 设备详情页右上角设置 | `settings-gear.png` | `MiuixIcons.os4.settings` | `devices_page_layers.dart` |
| 项圈地图页右上角设置 | `settings-gear.png` | `MiuixIcons.os4.settings` | `devices_collar_tabs.dart` |
| 项圈快捷功能页「设备设置」 | `settings-gear.png` | `LucideIcons.settings` | `devices_collar_function.dart` |
| 我的宠物列表行尾编辑 | `pet-edit.png` | `LucideIcons.pencil` | `profile_pet_editor_widgets.dart` |
| 我的宠物列表行尾分享 | `pet-share.png` | `LucideIcons.share2` | `profile_pet_editor_widgets.dart` |
| 宠物性别徽章（公 / 母） | `pet-sex-male.png` / `pet-sex-female.png` | `LucideIcons.mars` / `LucideIcons.venus` | `pet_gender.dart` |
| 「我的」页右上角消息通知 | `profile-header-message.png` | `MiuixIcons.os4.notifications` | `profile_page_header_widgets.dart` |
| 账号与安全：手机号 / 修改密码 | `profile-phone.png` / `profile-password.png` | `MiuixIcons.os4.phone` / `MiuixIcons.os4.lock` | `profile_page.dart` |
| 注销账号提示卡 | `profile-deactivate.png` | `LucideIcons.userX` | `profile_security_widgets.dart` |
| 帮助反馈 / 联系客服 | `help-feedback-icon.png` / `help-contact-icon.png` | `MiuixIcons.os4.messages` / `MiuixIcons.os4.phone` | `profile_page.dart` |
| 免责说明顶栏按钮 | `food-disclaimer-help-icon.png` | `MiuixIcons.os4.help` | `app_disclaimer_button.dart` |
| 地图位置气泡定位 | `map-location-pin.png` | `LucideIcons.mapPin` | `map_location_bubble.dart` |
| 导航 App 选择（高德 / 百度 / 腾讯） | `map-amap.png` / `map-baidu.png` / `map-tencent.png` | 统一 `LucideIcons.navigation` + 原品牌色圆底 | `map_navigation.dart`、`map_navigation_picker.dart`、`devices_collar_location.dart` |
| 问答页「大家都在问」 / 历史 / 删除 | `qa-hot-questions-icon.png` / `qa-history-icon.png` / `qa-history-delete-icon.png` | `LucideIcons.flame` / `LucideIcons.history` / `LucideIcons.trash2` | `knowledge_qa_widgets.dart`、`knowledge_qa_page.dart`、`knowledge_qa_history_page.dart` |
| 底部导航：设备 / 我的 | `nav-feeder.png` / `nav-profile.png` | `LucideIcons.monitorSmartphone` / `LucideIcons.userRound` | `pet_bottom_nav.dart` |
| 相机直播底部四个标签 | `camera-tab-device.png` / `camera-tab-talk.png` / `camera-tab-ptz.png` / `camera-tab-feature.png` | `LucideIcons.clapperboard` / `mic` / `switchCamera` / `layoutGrid` | `camera_live_page.dart` |
| 相机消息 / 回看入口 | `camera-messages-entry-icon.png` / `camera-playback-entry-icon.png` | `LucideIcons.messageCircle` / `LucideIcons.playCircle` | `camera_live_page.dart` |
| 各页日期选择按钮 | `calendar-icon.png` | `LucideIcons.calendarDays` | `devices_page_layers.dart`、`devices_collar_route.dart`、`devices_collar_tabs.dart`、`camera_messages_page.dart` |
| 添加设备流程：蓝牙 / 扫码 / Wi-Fi / 4G / 相册 | `device-add-bluetooth.png`、`device-add-phone-qr.png`、`device-add-wifi-icon.png`、`device-add-4g-icon.png`、`device-add-album.png` | `LucideIcons.bluetooth` / `qrCode` / `wifi` / `signal` / `images` | `device_add_flow_scan.dart`、`device_add_flow_network.dart`、`new_user_device_setup_flow.dart` |
| 设备页空态「添加设备」 | `device-add-entry.png` | `LucideIcons.plusCircle`（浅色圆角底） | `devices_main_widgets.dart` |
| 项圈绑定宠物空态 / 添加入口 | `new-user-create-pet.png` | `LucideIcons.pawPrint`（空态）/ `LucideIcons.plusCircle`（添加入口） | `devices_collar_pet_binding_sheet.dart` |
| 项圈详情底栏 / 喂食器底栏 | `collar-action-map.png`、`collar-action-route.png`、`collar-action-fence.png`、`collar-action-settings.png`、`feeder-device-entry.png`、`device-feed-bowl-icon.png`、`device-feed-plan-icon.png`、`device-feed-record-icon.png`、`camera-playback-entry-icon.png` | `LucideIcons.map` / `route` / `fence` / `layoutGrid` / `utensils` / `utensils` / `calendarClock` / `clipboardList` / `playCircle` | `devices_detail_menu.dart` |
| 喂食器功能入口卡 | `device-feed-bowl-icon.png` / `device-feed-plan-icon.png` | `LucideIcons.utensils` / `LucideIcons.calendarClock`（浅色圆角底） | `devices_page_layers.dart` |
| 智能喂食卡片 / 购买提示 / 服务介绍页 | `device-feed-bowl-icon.png`、`device-feed-plan-icon.png`、`device-feed-record-icon.png`、`feeder-device-entry.png` | `LucideIcons.utensils` / `calendarClock` / `clipboardList` / `soup` | `devices_smart_feeding_plan_card.dart`、`devices_smart_feeding_prompt.dart`、`devices_smart_feeding_service_page.dart` |
| 喂食份数加减按钮 | `feeder-portion-decrease-icon.png` / `feeder-portion-increase-icon.png` | `LucideIcons.minus` / `LucideIcons.plus` | `devices_feeder_controls.dart` |
| 喂食记录图标 / 记录标题 | `feeding-record-icon-plan.png` / `feeding-record-icon-manual.png` / `device-feed-record-icon.png` | `LucideIcons.calendarClock` / `hand` / `clipboardList` | `devices_feeder_records.dart`、`devices_feeder_feature.dart` |
| 安全围栏页右上角预览 | `collar-fence-preview-icon.png` | `LucideIcons.mapPin` | `devices_collar_fence.dart` |
| 护理订单子类（指甲 / 洗护 / 耳部 / 驱虫 / 洁牙 / 疫苗 / 其它） | `nail-trim-order-icon.png`、`bath-order-icon.png`、`ear-order-icon.png`、`deworm-order-icon.png`、`dental-order-icon.png`、`care-vaccine-heading-icon.png`、`care-order-icon.png` | `LucideIcons.scissors` / `showerHead` / `ear` / `bug` / `smile` / `syringe` / `hospital` | `profile_orders_widgets.dart` |
| 毛球 / 全能 AI / 云回看订单 | `points-order-icon.png`、`ai-order-icon.png`、`cloud-refresh-icon.png` | `LucideIcons.badgeDollarSign` / `sparkles` / `cloud` | `profile_orders_widgets.dart` |
| 订单支付状态（待支付 / 已支付 / 已取消） | `care-pending-payment.png`、`care-paid-payment.png`、`care-canceled.png` | 原有的状态圆底 + `LucideIcons.clock` / `circleCheck` / `circleX` | `profile_orders_widgets.dart` |
| 新手指南功能标题图标（新手必做 / 详细做法） | `guide-must-do-icon.png` / `guide-details-icon.png` | `MiuixIcons.os4.tasks` / `MiuixIcons.os4.book` | `pet_guide_page.dart` |
| 品种百科：汪星人 / 喵星人切换 | `pet-dog-icon.png` / `pet-cat-icon.png` | `LucideIcons.dog` / `LucideIcons.cat` | `pet_breed_wiki_widgets.dart` |
| 品种百科：榜单入口 / 榜单 hero / 详情「上榜」 | `ranking-beginner.png`、`ranking-companion.png`、`ranking-family.png` | `LucideIcons.badgeCheck` / `heart` / `house`（浅色圆角底） | `pet_breed_wiki_widgets.dart`、`pet_breed_wiki_rank_page.dart`、`pet_breed_wiki_detail_page.dart` |
| 品种百科：适养建议 / 健康建议标题 | `breed_guide/feeding.png` / `breed_guide/health.png` | `LucideIcons.utensilsCrossed` / `LucideIcons.heartPulse` | `pet_breed_wiki_detail_page.dart` |
| 营养搭配：能不能吃 / 拍照查食物 / 营养说明 / 为您推荐 | `pet-food-entry-caneat.png`、`pet-food-entry-scan.png`、`pet-food-entry-nutrition.png`、`pet-food-entry-recommend.png` | `LucideIcons.utensils` / `scanLine` / `chartPie` / `gift` | `pet_food_daily_page.dart` |
| 营养说明：一周所需营养 / 营养图谱 | `week-nutrition-icon.png` / `nutrition-chart-icon.png` | `LucideIcons.utensils` / `LucideIcons.chartPie`（浅色圆角底） | `pet_food_nutrition_page.dart` |
| 健康记录「今天的记录」 | `pet-daily-records-icon.png` | `LucideIcons.clipboardList` | `health_record_detail_page.dart` |
| 养宠政策页顶部 | `pet-quick-policy.png` | `LucideIcons.scrollText`（浅色圆角底） | `pet_policy_widgets.dart` |
| 相机 AI 列表 / 详情小节标题 | `assets/ai/ai_report_important_tip.png` | `LucideIcons.sparkles` | `camera_ai_common.dart` |
| 云回看未开通提示图 / 开通页猫爪 | `cloud-playback-upsell.png` / `paw-tap.png` | `LucideIcons.playCircle` / `LucideIcons.pawPrint` | `camera_card_review_page.dart`、`devices_cloud_service_widgets.dart` |
| 全 App 返回按钮 | `back-button.png`（实际早已改为矢量） | 保留原 `LucideIcons.chevronLeft` | `back_arrow.dart` |

## 保留未动的图片（不属于功能图标）

- 品牌 / 标识：`app-icon.png`、`meiqiu-mark.png`。
- 宠物与品种头像：`pet-*.png/.jpg`、`pet-type-*.png`、`profile-about-samoyed.png`、`breeds/*`。
- 商品 / 场景照片：`device-*.png`、`home-camera*.jpg`、`cloud-why-benefit*.jpg`、`food/*`、`pet_food/**`。
- 插画 / 空态 / 横幅：`pet-notice-board-card.png`、`auth-welcome-collage.png`、`pet_guide/guide-section-*.png`、`guide-cover-*.png`、`password-changed-notice.png`、`device-add-exit-board.webp`、`knowledge-qa-mascot.png`、`happy-time-made-complete-*.png`、`welfare-cover/detail/hero-*` 等。
- 启动 / 下拉刷新逐帧动画：`meiqiu-refresh-*.webp`。

## 一并清理的无引用旧图标（上表已替换的资源不重复列）

- 账号 / 设置：`camera-settings-gear.png`、`collar-voice-icon.png`、`collar-voice-sound-icon.png`、`collar-voice-favorite-icon.png`、`share-mode-qr.png`、`share-mode-account.png`、`new-user-scan-pet.png`、`profile-edit-nickname.png`、`profile-logout.png`、`profile-security.png`、`profile-empty-pet-add.png`、`desk-pet-settings-phone.png`、`back-button.png`。
- 设备 / 首页 / 项圈：`nav-home.png`、`nav-gift.png`、`home-header-add.png`、`home-header-message.png`、`home-pet-action-icon.png`、`home-pet-switch-arrow.png`、`pet-chat-message-icon.png`、`feeder-daily-broadcast-icon.png`、`map-location-navigate-icon.png`。
- 旧功能入口 / 入口图：`pet-quick-guide.png`、`pet-quick-caneat.png`、`pet-quick-breed.png`、`pet-species-dog.png`、`pet-food-store-icon.png`、`meal-plans-gift.png`、`happy-time-bgm-icon.png`、`happy-time-template-icon.png`、`happy-time-play-mark.png`、`app-disclaimer-icon.png`、`firmware-status-icon.png`。
- 订单 / 护理 / 福利旧图标：`order-icon-*.png`、`care-vaccine-dose-icon.png`、`care-why-heading-icon.png`、`care-vaccine-how-heading-icon.png`、`care-home-how-heading-icon.png`、`care-checkup-how-heading-icon.png`、`care-step-paid.png`、`care-step-booked.png`、`care-step-verify.png`、`care-step-completed.png`、`checkup-order-icon.png`、`booking-time-icon.png`、`welfare-goods-heading-icon.png`、`welfare-goods-refresh-icon.png`、`welfare-item-cloud.png`、`welfare-item-ai.png`、`welfare-records-icon.png`、`welfare-featured-star.png`、`membership-benefit-cloud.png`。
- 宠物 / 货币 / 其他：`pet-speech-icon-01.webp` ～ `pet-speech-icon-24.webp`、`furball-icon.png`、`furball-coin.png`。
- 旧目录 / 资源清理：`assets/pet_app/breed_ranking/`、`assets/pet_app/breed_guide/`、`assets/ai/`（并从 `pubspec.yaml` 删除对应声明）。

## 验证

- `dart format`：本次改动的 Dart 文件已格式化。
- `flutter analyze`：0 error、0 warning；仅保留改动前已有的 6 条 `discarded_futures` info。
- 未运行 App / 模拟器，未做截图或真机视觉验证（按仓库约定）。
