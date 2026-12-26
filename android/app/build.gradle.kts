import java.io.FileInputStream
import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}
val paymentWechatAppId =
    (project.findProperty("PAYMENT_WECHAT_APP_ID") as String?)?.trim().orEmpty()

// Flutter 会把 --dart-define-from-file=.env 的键值以 base64 编码的 `dart-defines`
// Gradle 属性传入。这里取 AMAP_ANDROID_API_KEY 填进 AndroidManifest 占位符，与 Dart
// 侧读的是同一份定义；未配置时留空，地图能力会在 Dart 侧关闭。
val amapAndroidApiKey: String = run {
    val encodedDefines = project.findProperty("dart-defines") as? String
    val fromDartDefine = encodedDefines
        ?.split(',')
        ?.asSequence()
        ?.filter { it.isNotBlank() }
        ?.map { String(Base64.getDecoder().decode(it), Charsets.UTF_8) }
        ?.firstOrNull { it.startsWith("AMAP_ANDROID_API_KEY=") }
        ?.substringAfter('=')
        ?.trim()
    fromDartDefine?.takeIf { it.isNotEmpty() }
        ?: System.getenv("AMAP_ANDROID_API_KEY")?.trim().orEmpty()
}

android {
    namespace = "com.haimingsun.meiqiu"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion
    buildFeatures {
        buildConfig = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications 的定时通知依赖 Java 8+ 时间 API 的 desugaring。
        isCoreLibraryDesugaringEnabled = true
    }

    testOptions {
        // JVM 单测中让 android.jar stub（如 Log）返回默认值而不是抛 “not mocked”。
        unitTests.isReturnDefaultValues = true
    }

    defaultConfig {
        applicationId = "com.haimingsun.meiqiu"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        multiDexEnabled = true
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["PAYMENT_WECHAT_APP_ID"] = paymentWechatAppId
        manifestPlaceholders["amapAndroidApiKey"] = amapAndroidApiKey
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String?
            keyPassword = keystoreProperties["keyPassword"] as String?
            storeFile = keystoreProperties["storeFile"]?.let { file(it) }
            storePassword = keystoreProperties["storePassword"] as String?
        }
    }

    buildTypes {
        debug {
            // 本地开发时使用与正式包一致的签名（key.properties 存在时），
            // 便于覆盖安装正式包做升级测试、并通过微信/支付宝/高德等 SDK 的签名校验；
            // 无 key.properties 的机器（如 CI）回退默认调试签名。
            if (keystorePropertiesFile.exists()) {
                signingConfig = signingConfigs.getByName("release")
            }
        }
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

// 包体裁剪：release 只打 Android 真机需要的两个 ABI，排除只服务模拟器的
// x86_64（约 78MB，占整包 16%）。
//
// 注意：**不要**写在 `buildTypes.release.ndk.abiFilters` 里——Flutter Gradle
// 插件在 apply 阶段会把 `defaultConfig.ndk.abiFilters` 重置为
// 「armeabi-v7a + arm64-v8a + x86_64」，而变体配置与 defaultConfig 取并集，
// 实测该写法无效（release 包里 x86_64 仍在，包体只差资源变动）。
// 这里改用 AGP Variant API 在 release 变体上排除 `lib/x86_64/**`：
// debug 变体不受影响（模拟器与真机都能继续 `flutter run`）。
// 如需进一步收窄，可改发 AAB（Play 按 ABI 自动拆分）或
// `flutter build apk --split-per-abi`（同时省下 x86_64 的 AOT 编译时间）。
androidComponents {
    onVariants(selector().withBuildType("release")) { variant ->
        variant.packaging.jniLibs.excludes.add("lib/x86_64/**")
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    implementation(fileTree("libs") { include("*.aar") })
    implementation("androidx.annotation:annotation:1.1.0")
    // 冷启动窗口（Android 12+ 的系统 SplashScreen）：只有拿到这支库才能注册
    // `setOnExitAnimationListener` 接管启动窗口的退出动画（用户口径 2026-10-15：
    // 真机上「带 logo 的启动窗口是往下关闭的，效果不好」）。库本身会把 1.0.1 的
    // 兼容实现按 SDK 版本分派，API 31 以下不再走它（见 MainActivity 里的判断）。
    implementation("androidx.core:core-splashscreen:1.0.1")
    implementation("com.google.code.gson:gson:2.10.1")
    implementation("com.tencent.mm.opensdk:wechat-sdk-android:6.8.24")
    implementation("com.alipay.sdk:alipaysdk-android:15.8.40")
    // 自建高德地图原生桥使用官方最新 Android SDK。
    // 该版本已适配 Android 16 高对比度/轮廓文字 API，避免
    // AccessibilityManager.isHighTextContrastEnabled 反射异常。
    implementation("com.amap.api:3dmap-location-search:11.2.100_loc11.2.100_sea9.8.1")
    // 高德 SDK 引用了 net.jafama.FastMath，但未把该依赖打进自身 jar；
    // 显式引入后 release 混淆不再缺类（避免 R8 时报 Missing class）。
    implementation("net.jafama:jafama:2.3.2")
    // 快乐时光原生视频拼接：Media3 Transformer 负责多视频串联与音频叠加。
    implementation("androidx.media3:media3-transformer:1.9.2")

    // WebRTC 预编译库，要求 Android 端 H265 收流可用。
    // io.getstream:stream-webrtc-android:1.3.10 (M125) 在 H265 媒体首包到达时会在
    // libjingle_peerconnection_so.so 的 worker 线程空指针崩溃（BuildId 95dd82a22fc11dbb），
    // 已替换为带 H265 编解码支持的 webrtc-sdk (M137+)，API 与 org.webrtc 完全一致。
    implementation("io.github.webrtc-sdk:android:137.7151.05")
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.jetbrains.kotlin:kotlin-test")
    testImplementation("org.mockito:mockito-core:5.0.0")
    // JVM 单测中提供 org.json 实现（Android 运行时自带，生产代码不受影响）。
    testImplementation("org.json:json:20240303")
}
