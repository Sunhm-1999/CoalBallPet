以下按当前源码默认环境（`maoqiu1`）展开；`{}` 表示运行时参数，表中不展开 query 参数。

范围：代码中已声明及实际调用的 HTTP/SSE 后端接口，包含第三方接口。

| 完整 URL | 功能描述 |
|---|---|
| `https://maoqiu1.zhushiai.com/coalballpet/auth/device-access-token` | 用设备身份换取设备 accessToken |
| `https://maoqiu1.zhushiai.com/coalballpet/device/media/webrtc/playback/start` | 创建录像回放 WebRTC 会话 |
| `https://maoqiu1.zhushiai.com/coalballpet/device/media/webrtc/playback/stop` | 结束录像回放 WebRTC 会话 |
| `https://maoqiu1.zhushiai.com/coalballpet/device/media/webrtc/start` | 创建实时视频 WebRTC 会话 |
| `https://maoqiu1.zhushiai.com/coalballpet/device/media/webrtc/stop` | 结束实时视频 WebRTC 会话 |
| `https://maoqiu1.zhushiai.com/coalballpet/device/media/webrtc/traffic/report` | 上报 WebRTC 媒体流量统计 |
| `https://maoqiu1.zhushiai.com/coalballpet/device/publish/setThing` | 向设备下发物模型指令 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices` | 分页获取账号下的设备列表 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/ai/events` | 分页查询指定日期的 AI 事件 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/ai/events/days` | 查询有 AI 事件的日期 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/ai/feedback` | 提交 AI 消息反馈或举报 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/ai/focus` | 获取或新增自定义关注 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/ai/focus/reorder` | 保存自定义关注排序 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/ai/focus/{id}` | 编辑自定义关注 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/ai/focus/{id}/delete` | 删除自定义关注 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/ai/focus/{id}/enabled` | 启用或停用自定义关注 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/ai/search` | 按关键词搜索 AI 事件 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/ai/state` | 查询设备 AI 权益状态 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/ai/summaries` | 查询指定日期的 AI 总结报告 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/ai/summaries/days` | 查询有 AI 总结报告的日期 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/ai/summaries/generate` | 触发今日 AI 总结生成 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/ai/summaries/quota` | 查询今日 AI 总结剩余生成次数 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/ai/summaries/schedule` | 查询今日 AI 总结生成调度状态 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/ai/summaries/{summaryId}/primary` | 查询 AI 总结段落关联的关键事件 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/bind` | 绑定账号与设备 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/bind_codes` | 生成设备二维码绑定码 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/binding_status/license/{license}` | 按 license 查询当前账号的设备绑定关系 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/binding_status/mac/{mac}` | 按蓝牙 MAC 查询当前账号的设备绑定关系 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/cloud_record_materials` | 分页获取云回看素材列表 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/device_events` | 分页查询设备事件列表 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/device_events/calendar` | 查询有设备事件的日期 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/events` | 按时间窗查询摄像机事件列表 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/events/days` | 查询有已就绪抓图事件的日期 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/firmware/check` | 检查设备固件是否有可用升级 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/firmware/upgrade` | 提交设备固件升级任务 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/firmware/upgrade/status` | 查询设备固件升级任务状态 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/geofences/save` | 新建或更新电子围栏 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/home/care_summary` | 获取宠物指定日期的饮水与进食摘要 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/home/pets/{petId}/voice_bubble` | 获取宠物语音气泡与语音额度、价格、余额 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{deviceId}/commands` | 向设备下发控制命令 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{deviceId}/geofences` | 分页获取设备电子围栏 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{deviceId}/geofences/{geofenceId}` | 获取电子围栏详情 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{deviceId}/geofences/{geofenceId}/delete` | 删除电子围栏 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{deviceId}/geofences/{geofenceId}/enabled` | 启用或停用电子围栏 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{deviceId}/leave` | 当前账号退出共享设备 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{deviceId}/pet_rebind` | 为项圈绑定或换绑宠物 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{deviceId}/ptz/start` | 启动摄像机云台转动 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{deviceId}/ptz/stop` | 停止摄像机云台转动 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{deviceId}/schedules` | 按类型获取设备计划 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{deviceId}/schedules/{scheduleId}/delete` | 删除设备计划 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{deviceId}/unbind` | 按设备 ID 解绑设备 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{license}/collar_alarm` | 开启或关闭项圈报警 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{license}/feed_voice` | 查询或上传出粮语音 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{license}/feed_voice/clear` | 清除出粮语音 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{license}/feed_voice/sync` | 同步出粮语音到设备 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{license}/feeder_storage` | 查询喂食器剩余粮食 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{license}/feeding_records` | 分页查询喂食记录；手动喂食后写入喂食记录 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{license}/feeding_records/stats` | 获取近 7 天或近 30 天喂养统计 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{license}/feeding_records/summary` | 获取喂食摘要 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{license}/location` | 获取设备当前定位或指定日期最后缓存位置 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{license}/location/refresh` | 下发一次实时定位指令 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{license}/smart_feeding` | 获取智能喂食状态 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{license}/smart_feeding/enabled` | 开启或关闭智能喂食 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{license}/temperature` | 查询项圈体表温度 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/items/{license}/water_level` | 查询饮水机水位、水温与水质 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/last_report/license/{license}` | 获取设备最后一次上报的 GPS 定位 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/memory_videos` | 分页获取旧版回忆视频列表 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/pets/{petId}/activity/days` | 查询有轨迹或运动数据的日期 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/pets/{petId}/activity/gps_distance_trend` | 获取宠物 GPS 里程趋势 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/pets/{petId}/activity/gps_track` | 获取宠物指定日期的 GPS 轨迹点 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/pets/{petId}/activity/routes/{routeId}` | 获取活动路线详情 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/pets/{petId}/activity/stats` | 获取宠物指定日期的运动统计 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/pets/{petId}/activity/track_path` | 获取服务端生成的沿道路轨迹 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/pets/{petId}/capabilities` | 获取宠物可用设备能力 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/pets/{petId}/metrics/food` | 获取宠物进食指标详情与趋势 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/pets/{petId}/metrics/water` | 获取宠物饮水指标详情与趋势 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/pets/{petId}/movement_health/overview` | 获取宠物运动健康概览 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/pets/{petId}/voice_capability/resolve_next_action` | 解析宠物语音能力下一步操作 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/play_alarm` | 对项圈触发一键报警 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/records/calendar` | 查询有录像的日期 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/records/segments` | 分页查询录像片段 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/schedules/save` | 保存设备计划 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/status/bind_code/{bindCode}` | 按绑定码查询设备在线与绑定状态 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/status/license/{license}` | 按 license 查询设备在线状态 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/unbind` | 按 license 解绑设备 |
| `https://maoqiu1.zhushiai.com/coalballpet/devices/update_name` | 修改设备名称 |
| `https://maoqiu1.zhushiai.com/coalballpet/happy_time_covers/manifest` | 按物种获取快乐时光品种封面清单 |
| `https://maoqiu1.zhushiai.com/coalballpet/knowledge_qa/config` | 获取知识问答配置、配额与价格 |
| `https://maoqiu1.zhushiai.com/coalballpet/knowledge_qa/messages` | SSE 流式提交知识问答提问 |
| `https://maoqiu1.zhushiai.com/coalballpet/knowledge_qa/sessions` | 分页获取问答历史会话 |
| `https://maoqiu1.zhushiai.com/coalballpet/knowledge_qa/sessions/{sessionId}/delete` | 删除知识问答会话 |
| `https://maoqiu1.zhushiai.com/coalballpet/knowledge_qa/sessions/{sessionId}/messages` | 获取问答会话的消息详情 |
| `https://maoqiu1.zhushiai.com/coalballpet/orders` | 分页获取我的订单列表 |
| `https://maoqiu1.zhushiai.com/coalballpet/orders/ai_service` | 获取全能 AI 服务余额、套餐目录与设备状态 |
| `https://maoqiu1.zhushiai.com/coalballpet/orders/ai_service/activate` | 开通全能 AI 服务 |
| `https://maoqiu1.zhushiai.com/coalballpet/orders/apple/verify` | 校验 App Store 交易并结算 |
| `https://maoqiu1.zhushiai.com/coalballpet/orders/cloud_storage` | 获取云回看（云存储）权益概览与设备生效状态 |
| `https://maoqiu1.zhushiai.com/coalballpet/orders/cloud_storage/activate` | 开通云回看（云存储）权益 |
| `https://maoqiu1.zhushiai.com/coalballpet/orders/devices/service_packages` | 按 license 获取设备云服务套餐台账 |
| `https://maoqiu1.zhushiai.com/coalballpet/orders/devices/{deviceId}/service_packages` | 获取设备云服务目录与开通状态 |
| `https://maoqiu1.zhushiai.com/coalballpet/orders/devices/{deviceId}/service_packages/purchase` | 创建设备云服务套餐订单 |
| `https://maoqiu1.zhushiai.com/coalballpet/orders/pet_like/make_up` | 为漏签日期补赞 |
| `https://maoqiu1.zhushiai.com/coalballpet/orders/{orderNo}/cancel` | 取消待支付订单 |
| `https://maoqiu1.zhushiai.com/coalballpet/orders/{orderNo}/detail` | 获取订单详情 |
| `https://maoqiu1.zhushiai.com/coalballpet/orders/{orderNo}/pay` | 为待支付订单续付 |
| `https://maoqiu1.zhushiai.com/coalballpet/pets/{petId}/avatar/thumb` | 获取宠物头像缩略图信息 |
| `https://maoqiu1.zhushiai.com/coalballpet/public/email_verification_codes` | 发送邮箱验证码 |
| `https://maoqiu1.zhushiai.com/coalballpet/public/login/code_or_register` | 验证码登录，未注册时自动注册 |
| `https://maoqiu1.zhushiai.com/coalballpet/public/phone_verification_codes` | 发送手机验证码 |
| `https://maoqiu1.zhushiai.com/coalballpet/public/ping` | 登录前网络连通性探测与首启联网预热 |
| `https://maoqiu1.zhushiai.com/coalballpet/public/token/refresh` | 刷新登录令牌 |
| `https://maoqiu1.zhushiai.com/coalballpet/users/account/deactivate` | 注销当前账号 |
| `https://maoqiu1.zhushiai.com/coalballpet/users/account/password/reset` | 重置当前账号密码 |
| `https://maoqiu1.zhushiai.com/coalballpet/users/account/password_verification_codes` | 发送修改密码验证码 |
| `https://maoqiu1.zhushiai.com/coalballpet/users/feedback` | 提交意见反馈 |
| `https://maoqiu1.zhushiai.com/coalballpet/users/home/pets` | 分页获取用户的宠物列表 |
| `https://maoqiu1.zhushiai.com/coalballpet/users/pet_share_invitations/accept` | 接受宠物分享邀请 |
| `https://maoqiu1.zhushiai.com/coalballpet/users/pet_share_invitations/preview` | 预览宠物分享邀请 |
| `https://maoqiu1.zhushiai.com/coalballpet/users/pets` | 创建宠物档案 |
| `https://maoqiu1.zhushiai.com/coalballpet/users/pets/photo_upload` | 上传宠物照片 |
| `https://maoqiu1.zhushiai.com/coalballpet/users/pets/quick` | 快速创建宠物档案 |
| `https://maoqiu1.zhushiai.com/coalballpet/users/pets/{petId}` | 更新宠物档案 |
| `https://maoqiu1.zhushiai.com/coalballpet/users/pets/{petId}/caregivers/{memberUserUid}` | 移除宠物的共享照护成员 |
| `https://maoqiu1.zhushiai.com/coalballpet/users/pets/{petId}/delete` | 删除自有宠物 |
| `https://maoqiu1.zhushiai.com/coalballpet/users/pets/{petId}/leave` | 退出被分享宠物的照护关系 |
| `https://maoqiu1.zhushiai.com/coalballpet/users/pets/{petId}/share` | 获取宠物分享成员概览 |
| `https://maoqiu1.zhushiai.com/coalballpet/users/pets/{petId}/share/refresh` | 刷新宠物分享邀请 |
| `https://maoqiu1.zhushiai.com/coalballpet/users/pets/{petId}/weight` | 保存宠物当前体重 |
| `https://maoqiu1.zhushiai.com/coalballpet/users/profile` | 获取或更新当前账号资料，同时用于校验登录态 |
| `https://maoqiu1.zhushiai.com/coalballpet/users/realtime/pet_motion/mqtt_config` | 获取宠物运动事件实时 MQTT 连接配置 |
| `https://maoqiu1.zhushiai.com/coalballpet/users/session/logout` | 退出当前登录会话 |
| `https://restapi.amap.com/v3/direction/driving` | 为轨迹贴路做驾车路径规划 |
| `https://restapi.amap.com/v3/direction/walking` | 为轨迹贴路做步行路径规划 |
| `https://restapi.amap.com/v3/geocode/regeo` | 逆地理编码：将经纬度解析为城市、区县和地址 |
| `https://dashscope.aliyuncs.com/api/v1/apps/72a6418176c1476dab7d64f77e264921/completion` | 拍照识别宠物食物并判断猫狗能否食用 |
