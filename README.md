<div align="center">
  <img src="assets/brand/meiqiu/final/meiqiu-cat-app-icon-rounded-1024.png" width="112" alt="煤球宠物 App 图标：一只举起爪子的黑色小猫" />

  # 煤球宠物

  **更柔软的养宠方式。**

  把宠物档案、健康记录、智能设备与共同回忆，放进一个 App。

  <br />

  **[下载 Android 体验包](https://github.com/Sunhm-1999/CoalBallPet/releases)** · **[反馈与建议](https://github.com/Sunhm-1999/CoalBallPet/issues/new)**
</div>

> 安装包与更新记录见 [GitHub Releases](https://github.com/Sunhm-1999/CoalBallPet/releases)。App 使用手机号验证码登录，未注册的手机号验证后会自动注册。

## 为什么做它

养宠的日常由许多小事组成：今天吃了多少、喝了多少水、什么时候该驱虫、出门时它在哪儿，以及刚才那个好玩的瞬间要放在哪里。

这些信息常常散落在不同的 App、相册和聊天记录里。煤球宠物以“这一只宠物”为中心，把照护、健康、设备和回忆收在一起——少切换几个 App，也多留下一点陪伴的证据。

## 你可以用它做什么

- **毛球小屋**：为每只宠物建立档案与专属形象；首页集中显示每日照护、签到、饮水与进食概览，以及“今天吃什么”“品种百科”“新手指南”等入口。
- **健康**：查看运动、进食、饮水、睡眠、体重、体温、如厕和步态等记录，设置健康目标与照护提醒，把日常变化留下来。
- **智能设备**：连接智能项圈、喂食器、饮水机、猫砂盆和摄像头，查看位置与轨迹、围栏、喂食/清洁计划、使用记录、实时画面与语音对讲。
- **问问毛球 · 今天吃什么**：养宠问答、拍照识别食物、营养说明、品种百科、新手指南与养宠政策，让“能不能吃”“该怎么选”这类问题就地有答案。
- **快乐时光**：从相册、设备画面或直接拍摄保存照片和视频，也可以写一段文字；按宠物和日期回看只属于自己的回忆。

## 三个产品取舍

- **以宠物为中心，而不是以功能为中心。** 切换当前宠物时，毛球小屋、健康与设备都围绕同一只宠物变化；用户不需要在每个页面重新选择“这次看的是谁”。
- **先让用户用起来，再连接硬件。** 没有绑定设备也能建档、获取养宠内容、查看照护与保存回忆；设备是增强项，不是第一天的门槛。部分未接入设备的能力提供虚拟体验入口。
- **把 AI 放在具体问题旁边。** “能不能吃”不是让用户先去问一个通用聊天框，而是在食物清单与拍照识别之后给出结论；问答也从照护场景和首页问题进入。

## 我的工作

这是我持续打磨的个人产品作品。我负责产品定义、体验设计（含品牌与设计系统）和 Flutter 客户端实现，这个仓库是它的客户端工程。

- **产品**：确定目标用户与核心价值，设计“毛球小屋 / 健康 / 设备 / 我的”的信息架构，以及建档、设备绑定、日常照护和回忆回看等主要流程。
- **设计**：完成“煤球”品牌形象、界面视觉与设计 token，沉淀可复用的字体、颜色、间距、圆角与动效规范。
- **工程**：用 Flutter 实现 Android / iOS 客户端，接入蓝牙、MQTT、地图、音视频、本地通知与 AI 识别等平台能力。

## 技术实现

- **框架与状态**：Flutter 3 / Dart 3；`flutter_riverpod` 管理跨页面与异步状态；按业务域拆分页面、Provider、Repository 与原生能力。
- **设备与实时链路**：蓝牙发现与配网、MQTT 设备事件、摄像头与喂食器的实时画面/对讲、设备计划与固件升级。
- **平台集成**：高德地图、支付宝/微信支付、拍照识别与养宠问答、相册与音视频处理、本地定时通知。
- **稳定性与体验**：统一请求与连接超时及降级文案；关键页面显式处理加载、空、错误与重试状态；用设计 token 统一 UI，并保持 320–600dp 宽度下的可用性。

## 本地运行

环境：Flutter 3、Dart `^3.12.2`。

```bash
git clone https://github.com/Sunhm-1999/CoalBallPet.git
cd CoalBallPet
flutter pub get
cp .env.example .env
# 编辑 .env，填入自己的本地 Key
flutter run --dart-define-from-file=.env
```

`.env` 已被 git 忽略，但 `flutter run` 不会自动读取它，运行时必须带
`--dart-define-from-file=.env`；`flutter build` 同理。Android Manifest 里的高德
Android Key 也会由 Gradle 从同一份定义注入，不需要手改清单。

需要的变量：

| 变量 | 用途 |
| --- | --- |
| `PET_FOOD_SCAN_DASHSCOPE_API_KEY` | 百炼「能不能吃」拍照识别 |
| `AMAP_ANDROID_API_KEY` | 高德 Android 地图 SDK |
| `AMAP_IOS_API_KEY` | 高德 iOS 地图 SDK |
| `AMAP_WEB_SERVICE_KEY` | 高德 Web 服务（逆地理编码、周边检索、路径规划） |

未配置对应 Key 时，识别功能会提示未配置，地图功能会降级为不可用占位。第三方 Key
会随安装包分发，正式发布建议改为经自己的服务端代理。

正式构建前还需配置 Android 发布签名（`android/key.properties` 与 keystore）；签名、
`.env` 与真实 Key 都不要提交到仓库。

## 反馈与联系

遇到问题或有产品建议，欢迎提 [Issue](https://github.com/Sunhm-1999/CoalBallPet/issues)；也欢迎直接通过 [GitHub](https://github.com/Sunhm-1999) 找到我。

## License

本项目采用 Apache-2.0 许可，详见 [LICENSE](LICENSE)。
