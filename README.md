# 煤球宠物

「煤球宠物」Flutter App 的精简工程副本，用于换肤与功能裁剪。

品牌源文件位于 `assets/brand/meiqiu/`；App 使用手绘黑色小猫图标，启动页、关于页和品牌文案都已改用煤球宠物。

## 保留内容

- `lib/`：应用源码
- `assets/`：`pubspec.yaml` 中声明的运行素材，以及字体许可文本
- `android/`、`ios/`、`macos/`、`linux/`、`windows/`、`web/`：各平台工程
- `pubspec.yaml`、`pubspec.lock`：依赖声明与版本锁定

## 运行

```bash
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

## 拷贝时已剔除

- Git 历史、构建缓存与构建产物、测试、开发工具、文档、日志、交付物
- 未在 `pubspec.yaml` 声明的素材备份（`assets/pet_cloud_only/`、`assets/家具/`、`assets/地毯/`、`assets/墙纸/`、`assets/盆栽/`、`assets/表盘/`、`assets/设备/` 等）
- 原发布签名与本地配置（`*.jks`、`android/key.properties`、`android/local.properties`）；需要打正式包时请配置自己的签名

源码与保留素材的内容保持原样，只做了文件级清理。
