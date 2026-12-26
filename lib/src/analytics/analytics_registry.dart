// 由 tool/analytics_registry.dart --gen 生成，请勿手工编辑。
// 数据来源：tool/analytics_registry.json（抽自 docs/埋点方案/）。
// 修改点位流程：先改 docs/埋点方案 → 重跑 tool/extract_analytics_registry.py → 再 --gen。
library;

/// 流程 ID 常量（`<域>_<流程>`，全局唯一）。
abstract final class AnalyticsFlowId {
  /// 注册后填邀请码
  static const String authInviteCode = 'auth_invite_code';

  /// 登录
  static const String authLogin = 'auth_login';

  /// 注册
  static const String authRegister = 'auth_register';

  /// 找回/重置/修改密码
  static const String authReset = 'auth_reset';

  /// 会话生命周期
  static const String authSession = 'auth_session';

  /// 健康记录 / 洗澡 / 疫苗
  static const String careHealth = 'care_health';

  /// 日常护理（记录/笔记/提醒）
  static const String careHome = 'care_home';

  /// 快乐时光视频
  static const String contentHappy = 'content_happy';

  /// 宠物分享（二维码/邀请加入）
  static const String contentShare = 'content_share';

  /// 赛事浏览（列表/详情/规则/奖品）
  static const String contestBrowse = 'contest_browse';

  /// 报名与投稿
  static const String contestEntry = 'contest_entry';

  /// 奖品与收货信息
  static const String contestReward = 'contest_reward';

  /// 投票与榜单
  static const String contestVote = 'contest_vote';

  /// 添加绑定设备
  static const String deviceAdd = 'device_add';

  /// 全能 AI（事件/总结/搜索/关注）
  static const String deviceAi = 'device_ai';

  /// 远程控制（喂食/清理/PTZ/报警/对讲）
  static const String deviceControl = 'device_control';

  /// 固件升级
  static const String deviceFirmware = 'device_firmware';

  /// 设备数据（喂食记录/统计/水温/体温/步数）
  static const String deviceHealth = 'device_health';

  /// 设备列表与详情
  static const String deviceManage = 'device_manage';

  /// 设备设置（计划/围栏/命名/解绑/成员）
  static const String deviceSettings = 'device_settings';

  /// 设备分享与共享成员
  static const String deviceShare = 'device_share';

  /// 语音对讲 / 出粮语音 / 声音事件
  static const String deviceVoice = 'device_voice';

  /// 卡回看 / 录像回看
  static const String livePlayback = 'live_playback';

  /// 直播/回看分享与被分享观看
  static const String liveShare = 'live_share';

  /// 实时观看
  static const String liveWatch = 'live_watch';

  /// 个人中心（宿主页）
  static const String meCenter = 'me_center';

  /// 到店预约
  static const String merchantBook = 'merchant_book';

  /// 门店浏览（附近/详情/评价）
  static const String merchantBrowse = 'merchant_browse';

  /// 服务评价
  static const String merchantReview = 'merchant_review';

  /// 隐私协议/免责声明
  static const String onboardConsent = 'onboard_consent';

  /// 首用引导（无宠物/无设备）
  static const String onboardGuide = 'onboard_guide';

  /// 冷启动到首屏
  static const String onboardStartup = 'onboard_startup';

  /// 版本与远程开关
  static const String onboardUpdate = 'onboard_update';

  /// 我的订单与已购权益
  static const String orderManage = 'order_manage';

  /// 会员中心与购买/续费
  static const String orderMember = 'order_member';

  /// 支付公共段（法币/毛球）
  static const String orderPay = 'order_pay';

  /// 服务套餐（云存储/全能AI/智能喂食/设备套服）
  static const String orderService = 'order_service';

  /// 毛球增购
  static const String orderTopup = 'order_topup';

  /// 帧耗时与卡顿（P2）
  static const String perfFrame = 'perf_frame';

  /// 宠物档案与详情
  static const String petArchive = 'pet_archive';

  /// 建宠物
  static const String petCreate = 'pet_create';

  /// 品种百科 / 能不能吃 / 政策 / 新手指南
  static const String petKnowledge = 'pet_knowledge';

  /// 宠物设置（改名/删除/离开/切换）
  static const String petSettings = 'pet_settings';

  /// 问问毛球（知识问答）
  static const String qaChat = 'qa_chat';

  /// 毛球小屋主流程
  static const String roomHome = 'room_home';

  /// 福利中心浏览（商品/活动/分类）
  static const String shopBrowse = 'shop_browse';

  /// 毛球兑换 / 福利领取 / 限时活动
  static const String shopExchange = 'shop_exchange';

  /// 商城下单（当前为本地假支付，勿计入交易漏斗）
  static const String shopOrder = 'shop_order';

  /// 签到 / 补签
  static const String taskCheckin = 'task_checkin';

  /// 每日必做
  static const String taskDaily = 'task_daily';

  /// 邀请好友
  static const String taskInvite = 'task_invite';

  /// 爱心点赞 / 爱心档案
  static const String taskLike = 'task_like';

  /// 门店任务（领取/到店核销）
  static const String taskStore = 'task_store';
}

/// 事件 ID 常量（流程内唯一；同名事件跨流程复用同一个常量）。
abstract final class AnalyticsEventKey {
  // ---- auth_invite_code ----
  /// auth_invite_code.page_view
  static const String pageView = 'page_view';

  /// auth_invite_code.result
  static const String result = 'result';

  /// auth_invite_code.skip
  static const String skip = 'skip';

  /// auth_invite_code.submit
  static const String submit = 'submit';
  // ---- auth_login ----
  /// auth_login.login_done
  static const String loginDone = 'login_done';

  /// auth_login.login_result
  static const String loginResult = 'login_result';

  /// auth_login.login_submit
  static const String loginSubmit = 'login_submit';

  /// auth_login.page_view
  static const String pageView2 = 'page_view';

  /// auth_login.panel_open
  static const String panelOpen = 'panel_open';

  /// auth_login.pets_probe_result
  static const String petsProbeResult = 'pets_probe_result';

  /// auth_login.terms_prompt_shown
  static const String termsPromptShown = 'terms_prompt_shown';

  /// auth_login.terms_toggle
  static const String termsToggle = 'terms_toggle';
  // ---- auth_register ----
  /// auth_register.auto_login_result
  static const String autoLoginResult = 'auto_login_result';

  /// auth_register.code_send_result
  static const String codeSendResult = 'code_send_result';

  /// auth_register.code_send_submit
  static const String codeSendSubmit = 'code_send_submit';

  /// auth_register.register_panel_open
  static const String registerPanelOpen = 'register_panel_open';

  /// auth_register.register_result
  static const String registerResult = 'register_result';

  /// auth_register.register_submit
  static const String registerSubmit = 'register_submit';

  /// auth_register.temporary_register_result
  static const String temporaryRegisterResult = 'temporary_register_result';
  // ---- auth_reset ----
  /// auth_reset.code_send_result
  static const String codeSendResult2 = 'code_send_result';

  /// auth_reset.relogin_required
  static const String reloginRequired = 'relogin_required';

  /// auth_reset.reset_open
  static const String resetOpen = 'reset_open';

  /// auth_reset.reset_result
  static const String resetResult = 'reset_result';

  /// auth_reset.reset_submit
  static const String resetSubmit = 'reset_submit';
  // ---- auth_session ----
  /// auth_session.app_background
  static const String appBackground = 'app_background';

  /// auth_session.app_foreground
  static const String appForeground = 'app_foreground';

  /// auth_session.deactivate_result（服务端产出）
  static const String deactivateResult = 'deactivate_result';

  /// auth_session.logout_result
  static const String logoutResult = 'logout_result';

  /// auth_session.relogin_click
  static const String reloginClick = 'relogin_click';

  /// auth_session.session_expired_view
  static const String sessionExpiredView = 'session_expired_view';

  /// auth_session.token_refresh
  static const String tokenRefresh = 'token_refresh';
  // ---- care_health ----
  /// care_health.bath_view
  static const String bathView = 'bath_view';

  /// care_health.health_view
  static const String healthView = 'health_view';

  /// care_health.metric_result
  static const String metricResult = 'metric_result';

  /// care_health.metric_submit
  static const String metricSubmit = 'metric_submit';

  /// care_health.trend_view
  static const String trendView = 'trend_view';

  /// care_health.vaccine_plan_result
  static const String vaccinePlanResult = 'vaccine_plan_result';

  /// care_health.vaccine_plan_submit
  static const String vaccinePlanSubmit = 'vaccine_plan_submit';

  /// care_health.vaccine_view
  static const String vaccineView = 'vaccine_view';
  // ---- care_home ----
  /// care_home.category_click
  static const String categoryClick = 'category_click';

  /// care_home.howto_view
  static const String howtoView = 'howto_view';

  /// care_home.note_view
  static const String noteView = 'note_view';

  /// care_home.page_view
  static const String pageView4 = 'page_view';

  /// care_home.rating_result
  static const String ratingResult = 'rating_result';

  /// care_home.rating_submit
  static const String ratingSubmit = 'rating_submit';

  /// care_home.record_result
  static const String recordResult = 'record_result';

  /// care_home.record_submit
  static const String recordSubmit = 'record_submit';

  /// care_home.reminder_due_push（服务端产出）
  static const String reminderDuePush = 'reminder_due_push';

  /// care_home.reminder_save_result
  static const String reminderSaveResult = 'reminder_save_result';

  /// care_home.reward_claim_result
  static const String rewardClaimResult = 'reward_claim_result';
  // ---- content_happy ----
  /// content_happy.bgm_custom
  static const String bgmCustom = 'bgm_custom';

  /// content_happy.bgm_preview
  static const String bgmPreview = 'bgm_preview';

  /// content_happy.bgm_select
  static const String bgmSelect = 'bgm_select';

  /// content_happy.clip_preview
  static const String clipPreview = 'clip_preview';

  /// content_happy.clip_select
  static const String clipSelect = 'clip_select';

  /// content_happy.cloud_gate_click
  static const String cloudGateClick = 'cloud_gate_click';

  /// content_happy.cloud_gate_result
  static const String cloudGateResult = 'cloud_gate_result';

  /// content_happy.cloud_gate_view
  static const String cloudGateView = 'cloud_gate_view';

  /// content_happy.complete_view
  static const String completeView = 'complete_view';

  /// content_happy.compose_result
  static const String composeResult = 'compose_result';

  /// content_happy.compose_start
  static const String composeStart = 'compose_start';

  /// content_happy.entry_click
  static const String entryClick4 = 'entry_click';

  /// content_happy.entry_view
  static const String entryView2 = 'entry_view';

  /// content_happy.export_click
  static const String exportClick = 'export_click';

  /// content_happy.export_result
  static const String exportResult = 'export_result';

  /// content_happy.make_step
  static const String makeStep = 'make_step';

  /// content_happy.publish_result
  static const String publishResult = 'publish_result';

  /// content_happy.tab_switch
  static const String tabSwitch = 'tab_switch';

  /// content_happy.template_select
  static const String templateSelect = 'template_select';

  /// content_happy.video_view
  static const String videoView = 'video_view';
  // ---- content_share ----
  /// content_share.entry_click
  static const String entryClick5 = 'entry_click';

  /// content_share.leave_result
  static const String leaveResult = 'leave_result';

  /// content_share.load_result
  static const String loadResult2 = 'load_result';

  /// content_share.member_remove_result
  static const String memberRemoveResult = 'member_remove_result';

  /// content_share.page_view
  static const String pageView8 = 'page_view';

  /// content_share.qr_refresh_result
  static const String qrRefreshResult = 'qr_refresh_result';

  /// content_share.qr_save_result
  static const String qrSaveResult = 'qr_save_result';
  // ---- contest_browse ----
  /// contest_browse.detail_view
  static const String detailView = 'detail_view';

  /// contest_browse.entry_stream_result
  static const String entryStreamResult = 'entry_stream_result';

  /// contest_browse.hall_view
  static const String hallView = 'hall_view';

  /// contest_browse.leaderboard_view
  static const String leaderboardView = 'leaderboard_view';

  /// contest_browse.my_entries_view
  static const String myEntriesView = 'my_entries_view';

  /// contest_browse.prizes_view
  static const String prizesView = 'prizes_view';

  /// contest_browse.rules_view
  static const String rulesView = 'rules_view';

  /// contest_browse.status_switch
  static const String statusSwitch = 'status_switch';
  // ---- contest_entry ----
  /// contest_entry.caption_submit
  static const String captionSubmit = 'caption_submit';

  /// contest_entry.entry_result
  static const String entryResult = 'entry_result';

  /// contest_entry.entry_start
  static const String entryStart = 'entry_start';

  /// contest_entry.entry_submit
  static const String entrySubmit = 'entry_submit';

  /// contest_entry.media_pick_result
  static const String mediaPickResult = 'media_pick_result';

  /// contest_entry.media_upload_result
  static const String mediaUploadResult = 'media_upload_result';

  /// contest_entry.review_state
  static const String reviewState = 'review_state';

  /// contest_entry.withdraw_click
  static const String withdrawClick = 'withdraw_click';
  // ---- contest_reward ----
  /// contest_reward.address_create_result
  static const String addressCreateResult = 'address_create_result';

  /// contest_reward.rank_awarded（服务端产出）
  static const String rankAwarded = 'rank_awarded';

  /// contest_reward.reward_view
  static const String rewardView = 'reward_view';

  /// contest_reward.shipping_result
  static const String shippingResult = 'shipping_result';

  /// contest_reward.shipping_submit
  static const String shippingSubmit = 'shipping_submit';

  /// contest_reward.shipping_view
  static const String shippingView = 'shipping_view';
  // ---- contest_vote ----
  /// contest_vote.result_view
  static const String resultView = 'result_view';

  /// contest_vote.share_result
  static const String shareResult = 'share_result';

  /// contest_vote.vote_click
  static const String voteClick = 'vote_click';

  /// contest_vote.vote_result
  static const String voteResult = 'vote_result';
  // ---- device_add ----
  /// device_add.abandon
  static const String abandon = 'abandon';

  /// device_add.bind_code_result
  static const String bindCodeResult = 'bind_code_result';

  /// device_add.bind_result
  static const String bindResult = 'bind_result';

  /// device_add.bind_submit
  static const String bindSubmit = 'bind_submit';

  /// device_add.ble_connect_result
  static const String bleConnectResult = 'ble_connect_result';

  /// device_add.ble_search_result
  static const String bleSearchResult = 'ble_search_result';

  /// device_add.method_select
  static const String methodSelect = 'method_select';

  /// device_add.naming_submit
  static const String namingSubmit = 'naming_submit';

  /// device_add.naming_view
  static const String namingView = 'naming_view';

  /// device_add.online_wait_result
  static const String onlineWaitResult = 'online_wait_result';

  /// device_add.page_view
  static const String pageView9 = 'page_view';

  /// device_add.permission_result
  static const String permissionResult = 'permission_result';

  /// device_add.precheck_result
  static const String precheckResult = 'precheck_result';

  /// device_add.scan_result
  static const String scanResult = 'scan_result';

  /// device_add.wifi_provision_result
  static const String wifiProvisionResult = 'wifi_provision_result';
  // ---- device_ai ----
  /// device_ai.entitlement_state
  static const String entitlementState = 'entitlement_state';

  /// device_ai.event_detail_view
  static const String eventDetailView = 'event_detail_view';

  /// device_ai.feedback_click
  static const String feedbackClick = 'feedback_click';

  /// device_ai.focus_save_result
  static const String focusSaveResult = 'focus_save_result';

  /// device_ai.messages_view
  static const String messagesView = 'messages_view';

  /// device_ai.purchase_view
  static const String purchaseView = 'purchase_view';

  /// device_ai.search_result
  static const String searchResult = 'search_result';

  /// device_ai.search_submit
  static const String searchSubmit = 'search_submit';

  /// device_ai.summary_generate_submit
  static const String summaryGenerateSubmit = 'summary_generate_submit';

  /// device_ai.summary_result
  static const String summaryResult = 'summary_result';
  // ---- device_control ----
  /// device_control.action_click
  static const String actionClick = 'action_click';

  /// device_control.feed_executed（服务端产出）
  static const String feedExecuted = 'feed_executed';

  /// device_control.result
  static const String result2 = 'result';

  /// device_control.submit
  static const String submit2 = 'submit';
  // ---- device_firmware ----
  /// device_firmware.check_result
  static const String checkResult = 'check_result';

  /// device_firmware.ota_progress
  static const String otaProgress = 'ota_progress';

  /// device_firmware.page_view
  static const String pageView10 = 'page_view';

  /// device_firmware.result
  static const String result3 = 'result';

  /// device_firmware.upgrade_submit
  static const String upgradeSubmit = 'upgrade_submit';
  // ---- device_health ----
  /// device_health.daily_highlights_view
  static const String dailyHighlightsView = 'daily_highlights_view';

  /// device_health.load_result
  static const String loadResult3 = 'load_result';

  /// device_health.range_switch
  static const String rangeSwitch2 = 'range_switch';

  /// device_health.record_detail_view
  static const String recordDetailView = 'record_detail_view';

  /// device_health.records_view
  static const String recordsView = 'records_view';

  /// device_health.stats_view
  static const String statsView = 'stats_view';
  // ---- device_manage ----
  /// device_manage.data_purge_result
  static const String dataPurgeResult = 'data_purge_result';

  /// device_manage.detail_view
  static const String detailView2 = 'detail_view';

  /// device_manage.feature_click
  static const String featureClick = 'feature_click';

  /// device_manage.list_refresh_result
  static const String listRefreshResult = 'list_refresh_result';

  /// device_manage.list_view
  static const String listView = 'list_view';

  /// device_manage.rename_result
  static const String renameResult2 = 'rename_result';

  /// device_manage.tab_switch
  static const String tabSwitch2 = 'tab_switch';

  /// device_manage.unbind_result
  static const String unbindResult = 'unbind_result';
  // ---- device_settings ----
  /// device_settings.fence_save_result
  static const String fenceSaveResult = 'fence_save_result';

  /// device_settings.item_click
  static const String itemClick = 'item_click';

  /// device_settings.network_change_result
  static const String networkChangeResult = 'network_change_result';

  /// device_settings.page_view
  static const String pageView11 = 'page_view';

  /// device_settings.plan_save_result
  static const String planSaveResult = 'plan_save_result';
  // ---- device_share ----
  /// device_share.invite_generate_result
  static const String inviteGenerateResult = 'invite_generate_result';

  /// device_share.join_accept_result
  static const String joinAcceptResult = 'join_accept_result';

  /// device_share.join_preview_result
  static const String joinPreviewResult = 'join_preview_result';

  /// device_share.member_remove_result
  static const String memberRemoveResult2 = 'member_remove_result';

  /// device_share.mode_select
  static const String modeSelect = 'mode_select';

  /// device_share.page_view
  static const String pageView12 = 'page_view';

  /// device_share.share_result
  static const String shareResult2 = 'share_result';
  // ---- device_voice ----
  /// device_voice.feed_voice_record_result
  static const String feedVoiceRecordResult = 'feed_voice_record_result';

  /// device_voice.feed_voice_view
  static const String feedVoiceView = 'feed_voice_view';

  /// device_voice.tab_switch
  static const String tabSwitch3 = 'tab_switch';

  /// device_voice.talk_result
  static const String talkResult = 'talk_result';

  /// device_voice.talk_start
  static const String talkStart = 'talk_start';

  /// device_voice.voice_event_action
  static const String voiceEventAction = 'voice_event_action';

  /// device_voice.voice_event_play
  static const String voiceEventPlay = 'voice_event_play';
  // ---- learn_course ----
  /// learn_course.course_list_view
  static const String courseListView = 'course_list_view';

  /// learn_course.course_open
  static const String courseOpen = 'course_open';

  /// learn_course.dependency
  static const String dependency = 'dependency';

  /// learn_course.honor_unlock
  static const String honorUnlock = 'honor_unlock';

  /// learn_course.honor_view
  static const String honorView = 'honor_view';

  /// learn_course.media
  static const String media = 'media';

  /// learn_course.media_pick_result
  static const String mediaPickResult2 = 'media_pick_result';

  /// learn_course.review_poll_result
  static const String reviewPollResult = 'review_poll_result';

  /// learn_course.review_result（服务端产出）
  static const String reviewResult = 'review_result';

  /// learn_course.review_submit
  static const String reviewSubmit = 'review_submit';

  /// learn_course.upload_result
  static const String uploadResult = 'upload_result';

  /// learn_course.upload_submit
  static const String uploadSubmit = 'upload_submit';

  /// learn_course.video_play_result
  static const String videoPlayResult = 'video_play_result';

  /// learn_course.video_view
  static const String videoView2 = 'video_view';
  // ---- learn_honor ----
  /// learn_honor.badge_click
  static const String badgeClick = 'badge_click';

  /// learn_honor.page_view
  static const String pageView13 = 'page_view';
  // ---- live_playback ----
  /// live_playback.connect_result
  static const String connectResult = 'connect_result';

  /// live_playback.ended
  static const String ended = 'ended';

  /// live_playback.first_frame
  static const String firstFrame = 'first_frame';

  /// live_playback.leave
  static const String leave2 = 'leave';

  /// live_playback.open
  static const String open = 'open';

  /// live_playback.seek
  static const String seek = 'seek';

  /// live_playback.speed_click
  static const String speedClick = 'speed_click';

  /// live_playback.timeline_loaded
  static const String timelineLoaded = 'timeline_loaded';
  // ---- live_share ----
  /// live_share.invalid_view
  static const String invalidView = 'invalid_view';

  /// live_share.link_open
  static const String linkOpen = 'link_open';

  /// live_share.share_create_result
  static const String shareCreateResult = 'share_create_result';

  /// live_share.viewer_first_frame
  static const String viewerFirstFrame = 'viewer_first_frame';

  /// live_share.viewer_join_result
  static const String viewerJoinResult = 'viewer_join_result';

  /// live_share.viewer_leave
  static const String viewerLeave = 'viewer_leave';
  // ---- live_watch ----
  /// live_watch.failed
  static const String failed = 'failed';

  /// live_watch.first_frame
  static const String firstFrame2 = 'first_frame';

  /// live_watch.leave
  static const String leave3 = 'leave';

  /// live_watch.mqtt_ready
  static const String mqttReady = 'mqtt_ready';

  /// live_watch.offer_ready
  static const String offerReady = 'offer_ready';

  /// live_watch.open
  static const String open2 = 'open';

  /// live_watch.playing
  static const String playing = 'playing';

  /// live_watch.quality_click
  static const String qualityClick = 'quality_click';

  /// live_watch.relay_fallback
  static const String relayFallback = 'relay_fallback';

  /// live_watch.session_ready
  static const String sessionReady = 'session_ready';

  /// live_watch.talk_result
  static const String talkResult2 = 'talk_result';
  // ---- me_center ----
  /// me_center.center_view
  static const String centerView = 'center_view';

  /// me_center.deactivate_confirm
  static const String deactivateConfirm = 'deactivate_confirm';

  /// me_center.deactivate_result
  static const String deactivateResult2 = 'deactivate_result';

  /// me_center.entry_click
  static const String entryClick6 = 'entry_click';

  /// me_center.feedback_result
  static const String feedbackResult = 'feedback_result';

  /// me_center.logout_click
  static const String logoutClick = 'logout_click';

  /// me_center.logout_confirm
  static const String logoutConfirm = 'logout_confirm';

  /// me_center.logout_result
  static const String logoutResult2 = 'logout_result';
  // ---- merchant_book ----
  /// merchant_book.booking_detail_view
  static const String bookingDetailView = 'booking_detail_view';

  /// merchant_book.booking_result
  static const String bookingResult = 'booking_result';

  /// merchant_book.booking_state（服务端产出）
  static const String bookingState = 'booking_state';

  /// merchant_book.booking_submit
  static const String bookingSubmit = 'booking_submit';

  /// merchant_book.cancel_result
  static const String cancelResult = 'cancel_result';

  /// merchant_book.reschedule_result
  static const String rescheduleResult = 'reschedule_result';

  /// merchant_book.slot_select
  static const String slotSelect = 'slot_select';

  /// merchant_book.time_view
  static const String timeView = 'time_view';

  /// merchant_book.verify_code_view
  static const String verifyCodeView = 'verify_code_view';
  // ---- merchant_browse ----
  /// merchant_browse.album_open
  static const String albumOpen = 'album_open';

  /// merchant_browse.book_start
  static const String bookStart = 'book_start';

  /// merchant_browse.filter_switch
  static const String filterSwitch = 'filter_switch';

  /// merchant_browse.location_permission_result
  static const String locationPermissionResult2 = 'location_permission_result';

  /// merchant_browse.reviews_view
  static const String reviewsView = 'reviews_view';

  /// merchant_browse.service_view
  static const String serviceView = 'service_view';

  /// merchant_browse.store_view
  static const String storeView = 'store_view';

  /// merchant_browse.stores_view
  static const String storesView = 'stores_view';
  // ---- merchant_review ----
  /// merchant_review.image_pick_result
  static const String imagePickResult = 'image_pick_result';

  /// merchant_review.image_upload_result
  static const String imageUploadResult = 'image_upload_result';

  /// merchant_review.rating_select
  static const String ratingSelect = 'rating_select';

  /// merchant_review.review_result
  static const String reviewResult2 = 'review_result';

  /// merchant_review.review_submit
  static const String reviewSubmit2 = 'review_submit';

  /// merchant_review.review_view
  static const String reviewView = 'review_view';

  /// merchant_review.tag_select
  static const String tagSelect = 'tag_select';
  // ---- onboard_consent ----
  /// onboard_consent.consent_accept
  static const String consentAccept = 'consent_accept';

  /// onboard_consent.consent_result
  static const String consentResult = 'consent_result';

  /// onboard_consent.consent_view
  static const String consentView = 'consent_view';

  /// onboard_consent.disclaimer_view
  static const String disclaimerView = 'disclaimer_view';
  // ---- onboard_guide ----
  /// onboard_guide.guide_device_entry
  static const String guideDeviceEntry = 'guide_device_entry';

  /// onboard_guide.guide_done
  static const String guideDone = 'guide_done';

  /// onboard_guide.guide_step
  static const String guideStep = 'guide_step';

  /// onboard_guide.guide_view
  static const String guideView = 'guide_view';
  // ---- onboard_startup ----
  /// onboard_startup.app_launch
  static const String appLaunch = 'app_launch';

  /// onboard_startup.bg_decode_result
  static const String bgDecodeResult = 'bg_decode_result';

  /// onboard_startup.home_first_frame
  static const String homeFirstFrame = 'home_first_frame';

  /// onboard_startup.home_pets_preload_result
  static const String homePetsPreloadResult = 'home_pets_preload_result';

  /// onboard_startup.session_restore_result
  static const String sessionRestoreResult = 'session_restore_result';

  /// onboard_startup.splash_progress_complete
  static const String splashProgressComplete = 'splash_progress_complete';

  /// onboard_startup.startup_destination
  static const String startupDestination = 'startup_destination';

  /// onboard_startup.startup_stage
  static const String startupStage = 'startup_stage';
  // ---- onboard_update ----
  /// onboard_update.flags_applied
  static const String flagsApplied = 'flags_applied';

  /// onboard_update.flags_fetch_result
  static const String flagsFetchResult = 'flags_fetch_result';

  /// onboard_update.version_gate
  static const String versionGate = 'version_gate';
  // ---- order_manage ----
  /// order_manage.copy_order_no
  static const String copyOrderNo = 'copy_order_no';

  /// order_manage.detail_view
  static const String detailView4 = 'detail_view';

  /// order_manage.entitlement_click
  static const String entitlementClick = 'entitlement_click';

  /// order_manage.entitlements_view
  static const String entitlementsView = 'entitlements_view';

  /// order_manage.filter_switch
  static const String filterSwitch3 = 'filter_switch';

  /// order_manage.list_view
  static const String listView2 = 'list_view';
  // ---- order_member ----
  /// order_member.benefit_view
  static const String benefitView = 'benefit_view';

  /// order_member.expired（服务端产出）
  static const String expired = 'expired';

  /// order_member.member_view
  static const String memberView = 'member_view';

  /// order_member.membership_state
  static const String membershipState = 'membership_state';

  /// order_member.plan_select
  static const String planSelect = 'plan_select';

  /// order_member.renewed（服务端产出）
  static const String renewed = 'renewed';
  // ---- order_pay ----
  /// order_pay.abandoned
  static const String abandoned = 'abandoned';

  /// order_pay.already_paid_reuse
  static const String alreadyPaidReuse = 'already_paid_reuse';

  /// order_pay.auth
  static const String auth = 'auth';

  /// order_pay.callback_received
  static const String callbackReceived = 'callback_received';

  /// order_pay.callback_rejected
  static const String callbackRejected = 'callback_rejected';

  /// order_pay.callback_verified
  static const String callbackVerified = 'callback_verified';

  /// order_pay.channel
  static const String channel = 'channel';

  /// order_pay.channel_app_missing
  static const String channelAppMissing = 'channel_app_missing';

  /// order_pay.channel_callback
  static const String channelCallback = 'channel_callback';

  /// order_pay.channel_launch_result
  static const String channelLaunchResult = 'channel_launch_result';

  /// order_pay.channel_launch_submit
  static const String channelLaunchSubmit = 'channel_launch_submit';

  /// order_pay.channel_select
  static const String channelSelect = 'channel_select';

  /// order_pay.channel_unavailable
  static const String channelUnavailable = 'channel_unavailable';

  /// order_pay.client
  static const String client = 'client';

  /// order_pay.code
  static const String code = 'code';

  /// order_pay.currency
  static const String currency = 'currency';

  /// order_pay.duplicate_attempt_blocked
  static const String duplicateAttemptBlocked = 'duplicate_attempt_blocked';

  /// order_pay.entitlement_granted（服务端产出）
  static const String entitlementGranted = 'entitlement_granted';

  /// order_pay.entitlement_probe_result
  static const String entitlementProbeResult = 'entitlement_probe_result';

  /// order_pay.expired（服务端产出）
  static const String expired2 = 'expired';

  /// order_pay.funnel_channel_paid
  static const String funnelChannelPaid = 'funnel_channel_paid';

  /// order_pay.funnel_channel_selected
  static const String funnelChannelSelected = 'funnel_channel_selected';

  /// order_pay.funnel_entitled
  static const String funnelEntitled = 'funnel_entitled';

  /// order_pay.funnel_launched
  static const String funnelLaunched = 'funnel_launched';

  /// order_pay.funnel_order_created
  static const String funnelOrderCreated = 'funnel_order_created';

  /// order_pay.funnel_settled
  static const String funnelSettled = 'funnel_settled';

  /// order_pay.funnel_view
  static const String funnelView = 'funnel_view';

  /// order_pay.iap_finish_result
  static const String iapFinishResult = 'iap_finish_result';

  /// order_pay.iap_finish_submit
  static const String iapFinishSubmit = 'iap_finish_submit';

  /// order_pay.iap_pending
  static const String iapPending = 'iap_pending';

  /// order_pay.iap_purchase_result
  static const String iapPurchaseResult = 'iap_purchase_result';

  /// order_pay.iap_purchase_start
  static const String iapPurchaseStart = 'iap_purchase_start';

  /// order_pay.iap_reconcile_result
  static const String iapReconcileResult = 'iap_reconcile_result';

  /// order_pay.iap_restore_click
  static const String iapRestoreClick = 'iap_restore_click';

  /// order_pay.iap_restore_result
  static const String iapRestoreResult = 'iap_restore_result';

  /// order_pay.iap_verify_result
  static const String iapVerifyResult = 'iap_verify_result';

  /// order_pay.iap_verify_retry
  static const String iapVerifyRetry = 'iap_verify_retry';

  /// order_pay.iap_verify_submit
  static const String iapVerifySubmit = 'iap_verify_submit';

  /// order_pay.indeterminate
  static const String indeterminate = 'indeterminate';

  /// order_pay.insufficient_points
  static const String insufficientPoints = 'insufficient_points';

  /// order_pay.layer
  static const String layer = 'layer';

  /// order_pay.network
  static const String network = 'network';

  /// order_pay.order_create_result
  static const String orderCreateResult = 'order_create_result';

  /// order_pay.order_create_submit
  static const String orderCreateSubmit = 'order_create_submit';

  /// order_pay.order_created
  static const String orderCreated = 'order_created';

  /// order_pay.paid_result（服务端产出）
  static const String paidResult = 'paid_result';

  /// order_pay.panel_close
  static const String panelClose = 'panel_close';

  /// order_pay.pay_flow_abandon
  static const String payFlowAbandon = 'pay_flow_abandon';

  /// order_pay.pay_result
  static const String payResult = 'pay_result';

  /// order_pay.pay_submit
  static const String paySubmit = 'pay_submit';

  /// order_pay.pay_view
  static const String payView = 'pay_view';

  /// order_pay.points_balance_view
  static const String pointsBalanceView = 'points_balance_view';

  /// order_pay.points_pay_result
  static const String pointsPayResult = 'points_pay_result';

  /// order_pay.points_pay_submit
  static const String pointsPaySubmit = 'points_pay_submit';

  /// order_pay.poll_finish
  static const String pollFinish = 'poll_finish';

  /// order_pay.poll_paused_background
  static const String pollPausedBackground = 'poll_paused_background';

  /// order_pay.poll_result
  static const String pollResult = 'poll_result';

  /// order_pay.poll_tick
  static const String pollTick = 'poll_tick';

  /// order_pay.poll_timeout
  static const String pollTimeout = 'poll_timeout';

  /// order_pay.price_changed_rejected（服务端产出）
  static const String priceChangedRejected = 'price_changed_rejected';

  /// order_pay.price_guard_mismatch
  static const String priceGuardMismatch = 'price_guard_mismatch';

  /// order_pay.reconcile_matched
  static const String reconcileMatched = 'reconcile_matched';

  /// order_pay.reconcile_unmatched
  static const String reconcileUnmatched = 'reconcile_unmatched';

  /// order_pay.refetch_result_click
  static const String refetchResultClick = 'refetch_result_click';

  /// order_pay.refunded（服务端产出）
  static const String refunded = 'refunded';

  /// order_pay.resume_pay_click
  static const String resumePayClick = 'resume_pay_click';

  /// order_pay.resume_pay_result
  static const String resumePayResult = 'resume_pay_result';

  /// order_pay.resume_pay_view
  static const String resumePayView = 'resume_pay_view';

  /// order_pay.server
  static const String server = 'server';

  /// order_pay.settle_result
  static const String settleResult = 'settle_result';

  /// order_pay.settle_submit
  static const String settleSubmit = 'settle_submit';

  /// order_pay.stage
  static const String stage = 'stage';

  /// order_pay.stale_discard
  static const String staleDiscard = 'stale_discard';

  /// order_pay.state_changed
  static const String stateChanged = 'state_changed';

  /// order_pay.user
  static const String user = 'user';
  // ---- order_service ----
  /// order_service.activate_result
  static const String activateResult = 'activate_result';

  /// order_service.granted（服务端产出）
  static const String granted2 = 'granted';

  /// order_service.package_select
  static const String packageSelect = 'package_select';

  /// order_service.quota_view
  static const String quotaView = 'quota_view';

  /// order_service.service_expiring_view
  static const String serviceExpiringView = 'service_expiring_view';

  /// order_service.service_view
  static const String serviceView2 = 'service_view';
  // ---- order_topup ----
  /// order_topup.option_select
  static const String optionSelect = 'option_select';

  /// order_topup.points_credited（服务端产出）
  static const String pointsCredited = 'points_credited';

  /// order_topup.topup_view
  static const String topupView = 'topup_view';
  // ---- perf_frame ----
  /// perf_frame.app_start_perf
  static const String appStartPerf = 'app_start_perf';

  /// perf_frame.frame_summary
  static const String frameSummary = 'frame_summary';

  /// perf_frame.image_load_result
  static const String imageLoadResult = 'image_load_result';
  // ---- pet_achievement ----
  /// pet_achievement.book_view
  static const String bookView = 'book_view';

  /// pet_achievement.customize_result
  static const String customizeResult = 'customize_result';

  /// pet_achievement.customize_submit
  static const String customizeSubmit = 'customize_submit';

  /// pet_achievement.customize_view
  static const String customizeView = 'customize_view';

  /// pet_achievement.detail_view
  static const String detailView5 = 'detail_view';
  // ---- pet_archive ----
  /// pet_archive.page_view
  static const String pageView14 = 'page_view';

  /// pet_archive.section_view
  static const String sectionView = 'section_view';

  /// pet_archive.weight_record_result
  static const String weightRecordResult = 'weight_record_result';
  // ---- pet_create ----
  /// pet_create.form_step
  static const String formStep = 'form_step';

  /// pet_create.form_submit
  static const String formSubmit = 'form_submit';

  /// pet_create.photo_capture_result
  static const String photoCaptureResult = 'photo_capture_result';

  /// pet_create.recognition_result
  static const String recognitionResult = 'recognition_result';

  /// pet_create.result
  static const String result4 = 'result';

  /// pet_create.retake_click
  static const String retakeClick = 'retake_click';

  /// pet_create.start
  static const String start = 'start';

  /// pet_create.upload_result
  static const String uploadResult2 = 'upload_result';
  // ---- pet_knowledge ----
  /// pet_knowledge.detail_view
  static const String detailView6 = 'detail_view';

  /// pet_knowledge.entry_view
  static const String entryView3 = 'entry_view';

  /// pet_knowledge.food_scan_result
  static const String foodScanResult = 'food_scan_result';

  /// pet_knowledge.food_scan_submit
  static const String foodScanSubmit = 'food_scan_submit';

  /// pet_knowledge.list_view
  static const String listView3 = 'list_view';

  /// pet_knowledge.page_view
  static const String pageView15 = 'page_view';

  /// pet_knowledge.policy_city_load_result
  static const String policyCityLoadResult = 'policy_city_load_result';

  /// pet_knowledge.search_result
  static const String searchResult2 = 'search_result';

  /// pet_knowledge.search_submit
  static const String searchSubmit2 = 'search_submit';
  // ---- pet_settings ----
  /// pet_settings.delete_result
  static const String deleteResult = 'delete_result';

  /// pet_settings.item_click
  static const String itemClick3 = 'item_click';

  /// pet_settings.leave_result
  static const String leaveResult2 = 'leave_result';

  /// pet_settings.page_view
  static const String pageView16 = 'page_view';

  /// pet_settings.pet_switch
  static const String petSwitch = 'pet_switch';

  /// pet_settings.rename_result
  static const String renameResult3 = 'rename_result';
  // ---- qa_chat ----
  /// qa_chat.ask_result
  static const String askResult = 'ask_result';

  /// qa_chat.ask_submit
  static const String askSubmit = 'ask_submit';

  /// qa_chat.charged
  static const String charged = 'charged';

  /// qa_chat.config_load_result
  static const String configLoadResult = 'config_load_result';

  /// qa_chat.feedback_click
  static const String feedbackClick2 = 'feedback_click';

  /// qa_chat.history_open
  static const String historyOpen = 'history_open';

  /// qa_chat.history_view
  static const String historyView = 'history_view';

  /// qa_chat.page_view
  static const String pageView17 = 'page_view';

  /// qa_chat.retry_click
  static const String retryClick = 'retry_click';

  /// qa_chat.sensitive_blocked
  static const String sensitiveBlocked = 'sensitive_blocked';

  /// qa_chat.session_delete_result
  static const String sessionDeleteResult = 'session_delete_result';

  /// qa_chat.stop_click
  static const String stopClick = 'stop_click';
  // ---- room_decor ----
  /// room_decor.decor_enter
  static const String decorEnter = 'decor_enter';

  /// room_decor.decor_exit
  static const String decorExit = 'decor_exit';

  /// room_decor.item_place
  static const String itemPlace = 'item_place';

  /// room_decor.item_select
  static const String itemSelect = 'item_select';

  /// room_decor.look_apply
  static const String lookApply = 'look_apply';

  /// room_decor.look_delete
  static const String lookDelete = 'look_delete';

  /// room_decor.look_rename
  static const String lookRename = 'look_rename';

  /// room_decor.look_save
  static const String lookSave = 'look_save';
  // ---- room_home ----
  /// room_home.care_reminder_click
  static const String careReminderClick = 'care_reminder_click';

  /// room_home.care_reminder_view
  static const String careReminderView = 'care_reminder_view';

  /// room_home.checkin_entry_click
  static const String checkinEntryClick = 'checkin_entry_click';

  /// room_home.checkin_entry_view
  static const String checkinEntryView = 'checkin_entry_view';

  /// room_home.feature_grid_click
  static const String featureGridClick = 'feature_grid_click';

  /// room_home.happy_time_entry_click
  static const String happyTimeEntryClick = 'happy_time_entry_click';

  /// room_home.happy_time_entry_view
  static const String happyTimeEntryView = 'happy_time_entry_view';

  /// room_home.mood_view
  static const String moodView = 'mood_view';

  /// room_home.movement_entry_click
  static const String movementEntryClick = 'movement_entry_click';

  /// room_home.pet_body_tap
  static const String petBodyTap = 'pet_body_tap';

  /// room_home.quick_entry_click
  static const String quickEntryClick = 'quick_entry_click';

  /// room_home.room_entry_click
  static const String roomEntryClick = 'room_entry_click';

  /// room_home.room_view
  static const String roomView = 'room_view';

  /// room_home.scene_enter
  static const String sceneEnter = 'scene_enter';

  /// room_home.speech_view
  static const String speechView = 'speech_view';

  /// room_home.task_entry_click
  static const String taskEntryClick = 'task_entry_click';

  /// room_home.task_entry_view
  static const String taskEntryView = 'task_entry_view';

  /// room_home.walk_anim_view
  static const String walkAnimView = 'walk_anim_view';
  // ---- room_purchase ----
  /// room_purchase.all_open_purchase
  static const String allOpenPurchase = 'all_open_purchase';

  /// room_purchase.device_lock_view
  static const String deviceLockView = 'device_lock_view';

  /// room_purchase.device_pack_purchase
  static const String devicePackPurchase = 'device_pack_purchase';

  /// room_purchase.room_entitled（服务端产出）
  static const String roomEntitled = 'room_entitled';

  /// room_purchase.soft_purchase
  static const String softPurchase = 'soft_purchase';

  /// room_purchase.soft_view
  static const String softView = 'soft_view';
  // ---- shop_browse ----
  /// shop_browse.banner_click
  static const String bannerClick = 'banner_click';

  /// shop_browse.campaign_view
  static const String campaignView = 'campaign_view';

  /// shop_browse.category_switch
  static const String categorySwitch = 'category_switch';

  /// shop_browse.page_view
  static const String pageView18 = 'page_view';

  /// shop_browse.product_click
  static const String productClick = 'product_click';

  /// shop_browse.product_detail_view
  static const String productDetailView = 'product_detail_view';

  /// shop_browse.product_view
  static const String productView = 'product_view';
  // ---- shop_exchange ----
  /// shop_exchange.benefit_bind_result
  static const String benefitBindResult = 'benefit_bind_result';

  /// shop_exchange.campaign_view
  static const String campaignView2 = 'campaign_view';

  /// shop_exchange.exchange_result
  static const String exchangeResult = 'exchange_result';

  /// shop_exchange.exchange_submit
  static const String exchangeSubmit = 'exchange_submit';

  /// shop_exchange.exchange_view
  static const String exchangeView = 'exchange_view';

  /// shop_exchange.item_click
  static const String itemClick4 = 'item_click';

  /// shop_exchange.item_view
  static const String itemView2 = 'item_view';

  /// shop_exchange.wallet_transaction_view
  static const String walletTransactionView = 'wallet_transaction_view';

  /// shop_exchange.wallet_view
  static const String walletView = 'wallet_view';
  // ---- shop_order ----
  /// shop_order.checkout_local_fake
  static const String checkoutLocalFake = 'checkout_local_fake';
  // ---- task_checkin ----
  /// task_checkin.checkin_result
  static const String checkinResult = 'checkin_result';

  /// task_checkin.checkin_submit
  static const String checkinSubmit = 'checkin_submit';

  /// task_checkin.checkin_view
  static const String checkinView = 'checkin_view';

  /// task_checkin.credited（服务端产出）
  static const String credited = 'credited';

  /// task_checkin.makeup_open
  static const String makeupOpen = 'makeup_open';

  /// task_checkin.makeup_result
  static const String makeupResult = 'makeup_result';

  /// task_checkin.makeup_submit
  static const String makeupSubmit = 'makeup_submit';
  // ---- task_daily ----
  /// task_daily.all_done
  static const String allDone = 'all_done';

  /// task_daily.category_switch
  static const String categorySwitch2 = 'category_switch';

  /// task_daily.center_view
  static const String centerView3 = 'center_view';

  /// task_daily.claim_click
  static const String claimClick = 'claim_click';

  /// task_daily.claim_result
  static const String claimResult = 'claim_result';

  /// task_daily.daily_item_view
  static const String dailyItemView = 'daily_item_view';

  /// task_daily.item_done
  static const String itemDone = 'item_done';

  /// task_daily.record_result
  static const String recordResult2 = 'record_result';

  /// task_daily.record_submit
  static const String recordSubmit2 = 'record_submit';

  /// task_daily.reward_credited（服务端产出）
  static const String rewardCredited = 'reward_credited';
  // ---- task_invite ----
  /// task_invite.bound（服务端产出）
  static const String bound = 'bound';

  /// task_invite.channel_click
  static const String channelClick = 'channel_click';

  /// task_invite.code_copy
  static const String codeCopy = 'code_copy';

  /// task_invite.invite_view
  static const String inviteView = 'invite_view';

  /// task_invite.reward_granted（服务端产出）
  static const String rewardGranted = 'reward_granted';

  /// task_invite.share_result
  static const String shareResult3 = 'share_result';
  // ---- task_like ----
  /// task_like.achievement_unlock（服务端产出）
  static const String achievementUnlock = 'achievement_unlock';

  /// task_like.card_tap
  static const String cardTap = 'card_tap';

  /// task_like.like_result
  static const String likeResult = 'like_result';

  /// task_like.profile_view
  static const String profileView = 'profile_view';

  /// task_like.redeem_view
  static const String redeemView = 'redeem_view';
  // ---- task_store ----
  /// task_store.claim_click
  static const String claimClick2 = 'claim_click';

  /// task_store.claim_result
  static const String claimResult2 = 'claim_result';

  /// task_store.scan_open
  static const String scanOpen = 'scan_open';

  /// task_store.scan_result
  static const String scanResult2 = 'scan_result';

  /// task_store.task_detail_view
  static const String taskDetailView = 'task_detail_view';

  /// task_store.task_list_view
  static const String taskListView = 'task_list_view';

  /// task_store.verified（服务端产出）
  static const String verified = 'verified';

  /// task_store.verify_result
  static const String verifyResult = 'verify_result';
}

/// 页面 ID 常量（`<域码>.<页面>`）。
abstract final class AnalyticsPageId {
  static const String appTabs = 'app.tabs';
  static const String authInviteCode = 'auth.invite_code';
  static const String authLogin = 'auth.login';
  static const String cameraMessageFeedbackSheet =
      'camera.message_feedback.sheet';
  static const String careBathRecord = 'care.bath_record';
  static const String careHealthDetail = 'care.health_detail';
  static const String careHome = 'care.home';
  static const String careNote = 'care.note';
  static const String careNoteHowto = 'care.note_howto';
  static const String carePetDetail = 'care.pet_detail';
  static const String careRecord = 'care.record';
  static const String careVaccineDetail = 'care.vaccine_detail';
  static const String contentHappyTime = 'content.happy_time';
  static const String contentShare = 'content.share';
  static const String contestCamera = 'contest.camera';
  static const String contestDetail = 'contest.detail';
  static const String contestEntryDetail = 'contest.entry_detail';
  static const String contestHall = 'contest.hall';
  static const String contestMyEntries = 'contest.my_entries';
  static const String contestPrizes = 'contest.prizes';
  static const String contestResult = 'contest.result';
  static const String contestRules = 'contest.rules';
  static const String contestShipping = 'contest.shipping';
  static const String contestSubmit = 'contest.submit';
  static const String contestVideo = 'contest.video';
  static const String deviceAddFlow = 'device.add_flow';
  static const String deviceAiEventDetail = 'device.ai_event_detail';
  static const String deviceAiFocus = 'device.ai_focus';
  static const String deviceAiFocusIntro = 'device.ai_focus_intro';
  static const String deviceAiMessages = 'device.ai_messages';
  static const String deviceAiSearch = 'device.ai_search';
  static const String deviceAiService = 'device.ai_service';
  static const String deviceAiSummary = 'device.ai_summary';
  static const String deviceAiSummaryDetail = 'device.ai_summary_detail';
  static const String deviceAiSummaryPrimary = 'device.ai_summary_primary';
  static const String deviceConnecting = 'device.connecting';
  static const String deviceDailyHighlights = 'device.daily_highlights';
  static const String deviceDailyHighlightsPlayback =
      'device.daily_highlights_playback';
  static const String deviceDetail = 'device.detail';
  static const String deviceFeedingStats = 'device.feeding_stats';
  static const String deviceFirmware = 'device.firmware';
  static const String deviceList = 'device.list';
  static const String healthCenter = 'health.center';
  static const String deviceNaming = 'device.naming';
  static const String devicePhoneQr = 'device.phone_qr';
  static const String devicePlanSheet = 'device.plan.sheet';
  static const String deviceSettings = 'device.settings';
  static const String deviceShare = 'device.share';
  static const String deviceShareJoin = 'device.share_join';
  static const String deviceShareModeSheet = 'device.share_mode.sheet';
  static const String deviceVoiceEvents = 'device.voice_events';
  static const String deviceVoiceFavorites = 'device.voice_favorites';
  static const String deviceWifiConfig = 'device.wifi_config';
  static const String feedVoiceSheet = 'feed_voice.sheet';
  static const String liveCardReview = 'live.card_review';
  static const String livePlayback = 'live.playback';
  static const String livePlaybackShareViewer = 'live.playback_share_viewer';
  static const String liveShareInvalid = 'live.share_invalid';
  static const String liveShareViewer = 'live.share_viewer';
  static const String liveVirtualWatch = 'live.virtual_watch';
  static const String liveWatch = 'live.watch';
  static const String meCenter = 'me.center';
  static const String merchantBooking = 'merchant.booking';
  static const String merchantBookings = 'merchant.bookings';
  static const String merchantMyAppointments = 'merchant.my_appointments';
  static const String merchantReview = 'merchant.review';
  static const String merchantReviews = 'merchant.reviews';
  static const String merchantService = 'merchant.service';
  static const String merchantStore = 'merchant.store';
  static const String merchantStores = 'merchant.stores';
  static const String merchantTime = 'merchant.time';
  static const String onboardAgreement = 'onboard.agreement';
  static const String onboardConsent = 'onboard.consent';
  static const String onboardDisclaimer = 'onboard.disclaimer';
  static const String onboardNewUserHome = 'onboard.new_user_home';
  static const String onboardSplash = 'onboard.splash';
  static const String orderAiUpgrade = 'order.ai_upgrade';
  static const String orderCloudService = 'order.cloud_service';
  static const String orderEntitlements = 'order.entitlements';
  static const String orderList = 'order.list';
  static const String orderMember = 'order.member';
  static const String orderPaySheet = 'order.pay.sheet';
  static const String orderSmartFeedingService = 'order.smart_feeding_service';
  static const String petArchive = 'pet.archive';
  static const String petBreedPicker = 'pet.breed_picker';
  static const String petCreate = 'pet.create';
  static const String petFood = 'pet.food';
  static const String petFoodCombo = 'pet.food_combo';
  static const String petFoodDaily = 'pet.food_daily';
  static const String petFoodDetail = 'pet.food_detail';
  static const String petFoodNutrition = 'pet.food_nutrition';
  static const String petFoodScanResult = 'pet.food_scan_result';
  static const String petGuide = 'pet.guide';
  static const String petGuideSection = 'pet.guide_section';
  static const String petPhotoCapture = 'pet.photo_capture';
  static const String petPolicy = 'pet.policy';
  static const String petReminderSheet = 'pet.reminder.sheet';
  static const String petSettings = 'pet.settings';
  static const String petWiki = 'pet.wiki';
  static const String petWikiDetail = 'pet.wiki_detail';
  static const String petWikiRank = 'pet.wiki_rank';
  static const String qaChat = 'qa.chat';
  static const String qaHistory = 'qa.history';
  static const String qaHistoryDay = 'qa.history_day';
  static const String roomHome = 'room.home';
  static const String shopBenefitDevicePicker = 'shop.benefit_device_picker';
  static const String shopBenefits = 'shop.benefits';
  static const String shopCampaign = 'shop.campaign';
  static const String shopExchange = 'shop.exchange';
  static const String shopHome = 'shop.home';
  static const String shopProduct = 'shop.product';
  static const String taskCenter = 'task.center';
  static const String taskCheckin = 'task.checkin';
  static const String taskDailyDetail = 'task.daily_detail';
  static const String taskDailyMessage = 'task.daily_message';
  static const String taskDailyRecord = 'task.daily_record';
  static const String taskDailyTaskDetail = 'task.daily_task_detail';
  static const String taskInvite = 'task.invite';
  static const String taskInviteCode = 'task.invite_code';
  static const String taskLikeProfile = 'task.like_profile';
  static const String taskStoreDetail = 'task.store_detail';
  static const String taskStoreScan = 'task.store_scan';
}

/// 页面 ID → 默认流程 ID（`02` §1 归属规则第 3 步）。
const Map<String, String> analyticsDefaultFlowByPageId = <String, String>{
  'app.tabs': 'room_home',
  'auth.invite_code': 'auth_invite_code',
  'auth.login': 'auth_login',
  'camera.message_feedback.sheet': 'device_ai',
  'care.bath_record': 'care_health',
  'care.health_detail': 'care_health',
  'care.home': 'care_home',
  'care.note': 'care_home',
  'care.note_howto': 'care_home',
  'care.pet_detail': 'care_home',
  'care.record': 'care_home',
  'care.vaccine_detail': 'care_health',
  'content.happy_time': 'content_happy',
  'content.share': 'content_share',
  'contest.camera': 'contest_entry',
  'contest.detail': 'contest_browse',
  'contest.entry_detail': 'contest_entry',
  'contest.hall': 'contest_browse',
  'contest.my_entries': 'contest_entry',
  'contest.prizes': 'contest_reward',
  'contest.result': 'contest_vote',
  'contest.rules': 'contest_browse',
  'contest.shipping': 'contest_reward',
  'contest.submit': 'contest_entry',
  'contest.video': 'contest_entry',
  'device.add_flow': 'device_add',
  'device.ai_event_detail': 'device_ai',
  'device.ai_focus': 'device_ai',
  'device.ai_focus_intro': 'device_ai',
  'device.ai_messages': 'device_ai',
  'device.ai_search': 'device_ai',
  'device.ai_service': 'device_ai',
  'device.ai_summary': 'device_ai',
  'device.ai_summary_detail': 'device_ai',
  'device.ai_summary_primary': 'device_ai',
  'device.connecting': 'device_add',
  'device.daily_highlights': 'device_health',
  'device.daily_highlights_playback': 'device_health',
  'device.detail': 'device_manage',
  'device.feeding_stats': 'device_health',
  'device.firmware': 'device_firmware',
  'device.list': 'device_manage',
  'health.center': 'care_health',
  'device.naming': 'device_add',
  'device.phone_qr': 'device_add',
  'device.plan.sheet': 'device_settings',
  'device.settings': 'device_settings',
  'device.share': 'device_share',
  'device.share_join': 'device_share',
  'device.share_mode.sheet': 'device_share',
  'device.voice_events': 'device_voice',
  'device.voice_favorites': 'device_voice',
  'device.wifi_config': 'device_add',
  'feed_voice.sheet': 'device_voice',
  'live.card_review': 'live_playback',
  'live.playback': 'live_playback',
  'live.playback_share_viewer': 'live_share',
  'live.share_invalid': 'live_share',
  'live.share_viewer': 'live_share',
  'live.virtual_watch': 'live_watch',
  'live.watch': 'live_watch',
  'me.center': 'me_center',
  'merchant.booking': 'merchant_book',
  'merchant.bookings': 'merchant_book',
  'merchant.my_appointments': 'merchant_book',
  'merchant.review': 'merchant_review',
  'merchant.reviews': 'merchant_browse',
  'merchant.service': 'merchant_browse',
  'merchant.store': 'merchant_browse',
  'merchant.stores': 'merchant_browse',
  'merchant.time': 'merchant_book',
  'onboard.agreement': 'onboard_consent',
  'onboard.consent': 'onboard_consent',
  'onboard.disclaimer': 'onboard_consent',
  'onboard.new_user_home': 'onboard_guide',
  'onboard.splash': 'onboard_startup',
  'order.ai_upgrade': 'order_service',
  'order.cloud_service': 'order_service',
  'order.entitlements': 'order_manage',
  'order.list': 'order_manage',
  'order.member': 'order_member',
  'order.pay.sheet': 'order_pay',
  'order.smart_feeding_service': 'order_service',
  'pet.archive': 'pet_archive',
  'pet.breed_picker': 'pet_create',
  'pet.create': 'pet_create',
  'pet.food': 'pet_knowledge',
  'pet.food_combo': 'pet_knowledge',
  'pet.food_daily': 'pet_knowledge',
  'pet.food_detail': 'pet_knowledge',
  'pet.food_nutrition': 'pet_knowledge',
  'pet.food_scan_result': 'pet_knowledge',
  'pet.guide': 'pet_knowledge',
  'pet.guide_section': 'pet_knowledge',
  'pet.photo_capture': 'pet_create',
  'pet.policy': 'pet_knowledge',
  'pet.reminder.sheet': 'care_home',
  'pet.settings': 'pet_settings',
  'pet.wiki': 'pet_knowledge',
  'pet.wiki_detail': 'pet_knowledge',
  'pet.wiki_rank': 'pet_knowledge',
  'qa.chat': 'qa_chat',
  'qa.history': 'qa_chat',
  'qa.history_day': 'qa_chat',
  'room.home': 'room_home',
  'shop.benefit_device_picker': 'shop_exchange',
  'shop.benefits': 'shop_exchange',
  'shop.campaign': 'shop_exchange',
  'shop.exchange': 'shop_exchange',
  'shop.home': 'shop_browse',
  'shop.product': 'shop_browse',
  'task.center': 'task_daily',
  'task.checkin': 'task_checkin',
  'task.daily_detail': 'task_daily',
  'task.daily_message': 'task_daily',
  'task.daily_record': 'task_daily',
  'task.daily_task_detail': 'task_daily',
  'task.invite': 'task_invite',
  'task.invite_code': 'auth_invite_code',
  'task.like_profile': 'task_like',
  'task.store_detail': 'task_store',
  'task.store_scan': 'task_store',
};

/// 事件 ID → 注册表声明的分型（用于调试面板与静态校验）。
const Map<String, String> analyticsEtypeByEventKey = <String, String>{
  'abandon': 'click',
  'abandoned': 'step',
  'achievement_unlock': 'server',
  'action_click': 'click',
  'action_play': 'click',
  'action_ready': 'step',
  'action_retry_click': 'click',
  'action_retry_result': 'result',
  'activate_result': 'result',
  'activation_click': 'click',
  'activation_view': 'view',
  'address_create_result': 'result',
  'album_open': 'click',
  'all_done': 'step',
  'all_open_purchase': 'click',
  'already_paid_reuse': 'step',
  'app_background': 'step',
  'app_foreground': 'step',
  'app_launch': 'step',
  'app_start_perf': 'step',
  'ask_result': 'result',
  'ask_submit': 'submit',
  'auth': 'step',
  'auto_login_result': 'result',
  'badge_click': 'click',
  'banner_click': 'click',
  'banner_dismiss': 'click',
  'bath_view': 'page',
  'benefit_bind_result': 'result',
  'benefit_view': 'view',
  'bg_decode_result': 'result',
  'bgm_custom': 'click',
  'bgm_preview': 'click',
  'bgm_select': 'click',
  'bind_code_result': 'result',
  'bind_result': 'result',
  'bind_submit': 'submit',
  'ble_connect_result': 'result',
  'ble_search_result': 'result',
  'book_start': 'click',
  'book_view': 'page',
  'booking_detail_view': 'page',
  'booking_result': 'result',
  'booking_state': 'server',
  'booking_submit': 'submit',
  'bound': 'server',
  'calendar_open': 'click',
  'callback_received': 'server',
  'callback_rejected': 'server',
  'callback_verified': 'server',
  'campaign_view': 'page',
  'cancel_result': 'result',
  'caption_submit': 'submit',
  'card_tap': 'click',
  'care_reminder_click': 'click',
  'care_reminder_view': 'view',
  'category_click': 'click',
  'category_switch': 'click',
  'center_view': 'page',
  'channel': 'step',
  'channel_app_missing': 'result',
  'channel_callback': 'step',
  'channel_click': 'click',
  'channel_launch_result': 'result',
  'channel_launch_submit': 'submit',
  'channel_select': 'step',
  'channel_unavailable': 'step',
  'charged': 'step',
  'check_result': 'result',
  'checkin_entry_click': 'click',
  'checkin_entry_view': 'view',
  'checkin_result': 'result',
  'checkin_submit': 'submit',
  'checkin_view': 'page',
  'checkout_local_fake': 'step',
  'claim_click': 'click',
  'claim_result': 'result',
  'client': 'step',
  'clip_preview': 'click',
  'clip_select': 'click',
  'cloud_gate_click': 'click',
  'cloud_gate_result': 'result',
  'cloud_gate_view': 'view',
  'code': 'step',
  'code_copy': 'click',
  'code_send_result': 'result',
  'code_send_submit': 'submit',
  'complete_view': 'view',
  'compose_result': 'result',
  'compose_start': 'submit',
  'config_load_result': 'result',
  'connect_result': 'result',
  'consent_accept': 'click',
  'consent_result': 'result',
  'consent_view': 'view',
  'copy_order_no': 'click',
  'course_list_view': 'page',
  'course_open': 'click',
  'credited': 'server',
  'currency': 'step',
  'customize_result': 'result',
  'customize_submit': 'submit',
  'customize_view': 'view',
  'daily_highlights_view': 'page',
  'daily_item_view': 'view',
  'data_purge_result': 'result',
  'date_select': 'click',
  'deactivate_confirm': 'view',
  'deactivate_result': 'result',
  'decor_enter': 'step',
  'decor_exit': 'step',
  'deeplink_parse_result': 'result',
  'delete_result': 'result',
  'dependency': 'step',
  'detail_view': 'page',
  'device_lock_view': 'view',
  'device_pack_purchase': 'click',
  'disclaimer_view': 'view',
  'draft_created': 'result',
  'draft_recreate_click': 'click',
  'duplicate_attempt_blocked': 'step',
  'ended': 'step',
  'entitlement_click': 'click',
  'entitlement_granted': 'step',
  'entitlement_probe_result': 'result',
  'entitlement_result': 'result',
  'entitlement_state': 'step',
  'entitlements_view': 'page',
  'entry_click': 'click',
  'entry_result': 'result',
  'entry_start': 'click',
  'entry_stream_result': 'result',
  'entry_submit': 'submit',
  'entry_view': 'view',
  'event_detail_view': 'page',
  'exchange_result': 'result',
  'exchange_submit': 'submit',
  'exchange_view': 'page',
  'expired': 'step',
  'export_click': 'click',
  'export_result': 'result',
  'failed': 'result',
  'feature_click': 'click',
  'feature_grid_click': 'click',
  'feed_executed': 'server',
  'feed_load_result': 'result',
  'feed_voice_record_result': 'result',
  'feed_voice_view': 'view',
  'feedback_click': 'click',
  'feedback_result': 'result',
  'fence_save_result': 'result',
  'filter_switch': 'click',
  'first_frame': 'step',
  'flags_applied': 'step',
  'flags_fetch_result': 'result',
  'focus_save_result': 'result',
  'food_scan_result': 'result',
  'food_scan_submit': 'submit',
  'form_step': 'step',
  'form_submit': 'submit',
  'frame_summary': 'step',
  'funnel_channel_paid': 'step',
  'funnel_channel_selected': 'step',
  'funnel_entitled': 'step',
  'funnel_launched': 'step',
  'funnel_order_created': 'step',
  'funnel_settled': 'step',
  'funnel_view': 'step',
  'gap_sync_result': 'result',
  'generated': 'server',
  'granted': 'server',
  'guide_device_entry': 'click',
  'guide_done': 'step',
  'guide_step': 'step',
  'guide_view': 'page',
  'hall_view': 'page',
  'happy_time_entry_click': 'click',
  'happy_time_entry_view': 'view',
  'health_view': 'page',
  'history_open': 'click',
  'history_view': 'page',
  'home_first_frame': 'step',
  'home_pets_preload_result': 'result',
  'honor_unlock': 'step',
  'honor_view': 'page',
  'howto_view': 'page',
  'iap_finish_result': 'result',
  'iap_finish_submit': 'submit',
  'iap_pending': 'step',
  'iap_purchase_result': 'result',
  'iap_purchase_start': 'submit',
  'iap_reconcile_result': 'result',
  'iap_restore_click': 'click',
  'iap_restore_result': 'result',
  'iap_verify_result': 'result',
  'iap_verify_retry': 'step',
  'iap_verify_submit': 'submit',
  'image_load_result': 'result',
  'image_pick_result': 'result',
  'image_preview_open': 'click',
  'image_upload_result': 'result',
  'indeterminate': 'step',
  'insufficient_points': 'view',
  'invalid_view': 'page',
  'invite_generate_result': 'result',
  'invite_view': 'page',
  'item_click': 'click',
  'item_done': 'step',
  'item_place': 'step',
  'item_select': 'click',
  'item_view': 'view',
  'job_progress_summary': 'result',
  'job_result': 'server',
  'job_submit': 'submit',
  'job_submit_result': 'result',
  'join_accept_result': 'result',
  'join_preview_result': 'result',
  'landing': 'step',
  'layer': 'step',
  'leaderboard_view': 'view',
  'leave': 'step',
  'leave_result': 'result',
  'library_view': 'view',
  'like_result': 'result',
  'link_open': 'step',
  'list_refresh_result': 'result',
  'list_view': 'page',
  'load_more': 'result',
  'load_result': 'result',
  'location_permission_result': 'result',
  'login_done': 'step',
  'login_result': 'result',
  'login_submit': 'submit',
  'logout_click': 'click',
  'logout_confirm': 'view',
  'logout_result': 'result',
  'look_apply': 'step',
  'look_delete': 'step',
  'look_delete_confirm': 'view',
  'look_delete_result': 'result',
  'look_rename': 'step',
  'look_rename_result': 'result',
  'look_rename_submit': 'submit',
  'look_save': 'step',
  'look_switch_result': 'result',
  'make_step': 'step',
  'makeup_open': 'click',
  'makeup_result': 'result',
  'makeup_submit': 'submit',
  'map_interact': 'click',
  'mark_read': 'step',
  'mark_read_result': 'result',
  'master_poll_summary': 'result',
  'master_result': 'server',
  'master_submit': 'submit',
  'media': 'step',
  'media_pick_result': 'result',
  'media_upload_result': 'result',
  'member_remove_result': 'result',
  'member_view': 'page',
  'membership_state': 'step',
  'messages_view': 'page',
  'method_select': 'click',
  'metric_result': 'result',
  'metric_submit': 'submit',
  'mode_select': 'click',
  'mood_view': 'view',
  'movement_entry_click': 'click',
  'mqtt_connect_result': 'result',
  'mqtt_ready': 'step',
  'my_entries_view': 'page',
  'naming_submit': 'submit',
  'naming_view': 'page',
  'network': 'step',
  'network_change_result': 'result',
  'note_view': 'page',
  'offer_ready': 'step',
  'online_wait_result': 'result',
  'open': 'page',
  'option_select': 'click',
  'order_create_result': 'result',
  'order_create_submit': 'submit',
  'order_created': 'step',
  'order_result': 'result',
  'ota_progress': 'step',
  'package_select': 'click',
  'page_view': 'page',
  'paid_result': 'result',
  'panel_close': 'click',
  'panel_open': 'click',
  'pay_flow_abandon': 'step',
  'pay_method_click': 'click',
  'pay_result': 'result',
  'pay_sheet_view': 'view',
  'pay_submit': 'submit',
  'pay_view': 'view',
  'permission_request_result': 'result',
  'permission_result': 'result',
  'pet_body_tap': 'click',
  'pet_switch': 'click',
  'pets_probe_result': 'result',
  'photo_bind_result': 'result',
  'photo_cancel': 'result',
  'photo_capture_result': 'result',
  'photo_source_select': 'click',
  'photo_source_view': 'view',
  'plan_save_result': 'result',
  'plan_select': 'click',
  'playback_click': 'click',
  'playing': 'step',
  'points_balance_view': 'view',
  'points_credited': 'server',
  'points_pay_result': 'result',
  'points_pay_submit': 'submit',
  'policy_city_load_result': 'result',
  'poll_finish': 'result',
  'poll_paused_background': 'step',
  'poll_result': 'result',
  'poll_tick': 'step',
  'poll_timeout': 'step',
  'post_view': 'view',
  'precheck_result': 'result',
  'presence_result': 'result',
  'preview_detail_view': 'page',
  'preview_ready_view': 'page',
  'price_changed_rejected': 'step',
  'price_guard_mismatch': 'result',
  'primary_suppressed': 'view',
  'prizes_view': 'page',
  'product_click': 'click',
  'product_detail_view': 'page',
  'product_view': 'view',
  'profile_view': 'page',
  'publish_result': 'result',
  'purchase_result': 'result',
  'purchase_view': 'view',
  'push_token_result': 'result',
  'qr_refresh_result': 'result',
  'qr_save_result': 'result',
  'quality_click': 'click',
  'quick_entry_click': 'click',
  'quiet_hours_save_result': 'result',
  'quota_view': 'view',
  'range_switch': 'click',
  'rank_awarded': 'server',
  'rating_result': 'result',
  'rating_select': 'click',
  'rating_submit': 'submit',
  'ready_click': 'click',
  'ready_view': 'page',
  'received': 'step',
  'recognition_result': 'result',
  'recognize_result': 'result',
  'recognize_submit': 'submit',
  'reconcile_matched': 'server',
  'reconcile_unmatched': 'server',
  'record_detail_view': 'page',
  'record_result': 'result',
  'record_submit': 'submit',
  'records_view': 'page',
  'redeem_view': 'view',
  'refetch_result_click': 'click',
  'refunded': 'step',
  'register_panel_open': 'click',
  'register_result': 'result',
  'register_submit': 'submit',
  'relay_fallback': 'step',
  'relogin_click': 'click',
  'relogin_required': 'step',
  'reminder_due_push': 'server',
  'reminder_save_result': 'result',
  'rename_result': 'result',
  'rename_submit': 'submit',
  'renewed': 'server',
  'reschedule_result': 'result',
  'reset_open': 'click',
  'reset_result': 'result',
  'reset_submit': 'submit',
  'result': 'result',
  'result_view': 'page',
  'resume': 'step',
  'resume_pay_click': 'click',
  'resume_pay_result': 'result',
  'resume_pay_view': 'view',
  'retake_click': 'click',
  'retry_click': 'click',
  'review_poll_result': 'step',
  'review_result': 'result',
  'review_state': 'step',
  'review_submit': 'submit',
  'review_view': 'page',
  'reviews_view': 'page',
  'reward_claim_result': 'result',
  'reward_credited': 'server',
  'reward_granted': 'server',
  'reward_view': 'page',
  'room_entitled': 'server',
  'room_entry_click': 'click',
  'room_view': 'page',
  'rules_view': 'page',
  'scan_open': 'click',
  'scan_result': 'result',
  'scene_enter': 'step',
  'search_result': 'result',
  'search_submit': 'submit',
  'section_view': 'view',
  'seek': 'click',
  'sensitive_blocked': 'step',
  'server': 'step',
  'service_expiring_view': 'view',
  'service_view': 'page',
  'session_delete_result': 'result',
  'session_expired_view': 'view',
  'session_ready': 'step',
  'session_restore_result': 'result',
  'settings_view': 'page',
  'settle_result': 'result',
  'settle_submit': 'submit',
  'share_create_result': 'result',
  'share_result': 'result',
  'shipping_result': 'result',
  'shipping_submit': 'submit',
  'shipping_view': 'page',
  'skip': 'click',
  'slot_select': 'click',
  'soft_purchase': 'click',
  'soft_view': 'view',
  'speech_view': 'view',
  'speed_click': 'click',
  'splash_progress_complete': 'step',
  'stage': 'step',
  'stale_discard': 'step',
  'start': 'click',
  'startup_destination': 'step',
  'startup_stage': 'step',
  'state_changed': 'server',
  'stats_load_result': 'result',
  'stats_view': 'page',
  'status_switch': 'click',
  'stop_click': 'click',
  'store_view': 'page',
  'stores_view': 'page',
  'submit': 'submit',
  'summary_generate_submit': 'submit',
  'summary_result': 'result',
  'tab_switch': 'click',
  'tag_select': 'click',
  'talk_result': 'result',
  'talk_start': 'click',
  'task_detail_view': 'page',
  'task_entry_click': 'click',
  'task_entry_view': 'view',
  'task_list_view': 'view',
  'template_select': 'click',
  'temporary_register_result': 'result',
  'terms_prompt_shown': 'view',
  'terms_toggle': 'click',
  'time_view': 'page',
  'timeline_loaded': 'step',
  'toggle_click': 'click',
  'token_refresh': 'result',
  'topup_view': 'view',
  'track_load_result': 'result',
  'trend_view': 'view',
  'unbind_result': 'result',
  'unknown_scene': 'view',
  'unlock_click': 'click',
  'unlock_view': 'view',
  'upgrade_submit': 'submit',
  'upload_result': 'result',
  'upload_submit': 'submit',
  'user': 'step',
  'vaccine_plan_result': 'result',
  'vaccine_plan_submit': 'submit',
  'vaccine_view': 'page',
  'verified': 'server',
  'verify_code_view': 'view',
  'verify_result': 'result',
  'version_gate': 'step',
  'video_play_result': 'result',
  'video_view': 'view',
  'viewer_first_frame': 'step',
  'viewer_join_result': 'result',
  'viewer_leave': 'step',
  'voice_event_action': 'click',
  'voice_event_play': 'click',
  'vote_click': 'click',
  'vote_result': 'result',
  'walk_anim_view': 'view',
  'walk_progress_view': 'view',
  'wallet_transaction_view': 'view',
  'wallet_view': 'page',
  'weight_record_result': 'result',
  'wifi_provision_result': 'result',
  'withdraw_click': 'click',
};

/// 流程 ID → 所属域（报表分组使用）。
const Map<String, String> analyticsDomainByFlowId = <String, String>{
  'auth_invite_code': 'auth',
  'auth_login': 'auth',
  'auth_register': 'auth',
  'auth_reset': 'auth',
  'auth_session': 'auth',
  'care_health': 'care',
  'care_home': 'care',
  'content_happy': 'content',
  'content_share': 'content',
  'contest_browse': 'contest',
  'contest_entry': 'contest',
  'contest_reward': 'contest',
  'contest_vote': 'contest',
  'device_add': 'device',
  'device_ai': 'device',
  'device_control': 'device',
  'device_firmware': 'device',
  'device_health': 'device',
  'device_manage': 'device',
  'device_settings': 'device',
  'device_share': 'device',
  'device_voice': 'device',
  'learn_course': 'learn',
  'learn_honor': 'learn',
  'live_playback': 'live',
  'live_share': 'live',
  'live_watch': 'live',
  'me_center': 'me',
  'merchant_book': 'merchant',
  'merchant_browse': 'merchant',
  'merchant_review': 'merchant',
  'onboard_consent': 'onboard',
  'onboard_guide': 'onboard',
  'onboard_startup': 'onboard',
  'onboard_update': 'onboard',
  'order_manage': 'order',
  'order_member': 'order',
  'order_pay': 'order',
  'order_service': 'order',
  'order_topup': 'order',
  'perf_frame': 'perf',
  'pet_archive': 'pet',
  'pet_create': 'pet',
  'pet_knowledge': 'pet',
  'pet_settings': 'pet',
  'qa_chat': 'qa',
  'room_home': 'room',
  'shop_browse': 'shop',
  'shop_exchange': 'shop',
  'shop_order': 'shop',
  'task_checkin': 'task',
  'task_daily': 'task',
  'task_invite': 'task',
  'task_like': 'task',
  'task_store': 'task',
};
