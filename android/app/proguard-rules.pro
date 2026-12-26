# AMap 3D 地图 SDK（3dmap-location-search 11.2.100）
# native 库 libAMapSDK_MAP_v11_2_100.so 按类名字符串查找 Java 类，
# R8 混淆/裁剪后类名改变会导致 FindClass 失败、JNI abort（java_class == null）。
# 保持规则缺失时，release 包打开地图页即闪退。
-keep class com.amap.api.maps.** { *; }
-keep class com.amap.api.col.** { *; }
-keep class com.autonavi.amap.mapcore.** { *; }
-keep class com.autonavi.base.ae.gmap.** { *; }
-keep class com.autonavi.base.amap.mapcore.** { *; }
-keep class com.autonavi.base.amap.api.** { *; }
-keep class com.autonavi.amap.mapcore.VirtualEarthProjection { *; }
-keep class com.autonavi.amap.mapcore.MapProjection { *; }
-keep class com.autonavi.amap.mapcore.MsgProcessor { *; }

# 保留所有 native 方法类名与方法名，避免 R8 改名破坏 JNI 绑定
-keepclasseswithmembernames class * {
    native <methods>;
}

# WebRTC 预编译库（io.github.webrtc-sdk，M137）在 JNI_OnLoad 阶段通过
# FindClass("org/jni_zero/JniInit") 完成 native 方法注册；该类仅被 native
# 引用、Java 侧无引用，R8 会把整个 org.jni_zero 包裁剪掉，导致加载
# libjingle_peerconnection_so.so 时 fatal（Failed to find class）闪退。
# org.webrtc 包同理会被 native FindClass 查找（NetworkMonitor 等），一并保留。
-keep class org.webrtc.** { *; }
-keep class org.jni_zero.** { *; }

# 高德 SDK 引用的可选高精度 GNSS 定位模块未随包发布，
# R8 全量模式会因缺少该类而报错；应用未直接使用该功能，按 AGP 建议忽略。
-dontwarn com.amap.ams.gnss.GnssSoftLocator

# shared_preferences_android 的 Pigeon 生成类（`SharedPreferencesApiRegistrar` 等）
# 只在 Dart 侧通过 Pigeon 通道按方法名调用，Java 侧看不到这些方法的静态引用；
# release 的 R8 会把它们裁掉/改名，运行期抛：
#   NoSuchMethodError: ...SharedPreferencesApiRegistrar.getAll(...)
# 表现是协议同意标记读不到（每次冷启动重弹协议），其他 shared_preferences 数据
# 也会静默失效。整包保留，并在 Pigeon 类上也兜一层。
-keep class io.flutter.plugins.sharedpreferences.** { *; }
-keepclassmembers class io.flutter.plugins.sharedpreferences.** { *; }
-keep class dev.flutter.pigeon.** { *; }
-keepclassmembers class dev.flutter.pigeon.** { *; }
