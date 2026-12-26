package com.haimingsun.meiqiu

import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.animation.DecelerateInterpolator
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import com.haimingsun.meiqiu.amap.NativeAmapPreloader
import com.haimingsun.meiqiu.amap.NativeAmapViewFactory
import com.haimingsun.meiqiu.camera.CameraPermissionChannel
import com.haimingsun.meiqiu.device.BlePermissionChannel
import com.haimingsun.meiqiu.payments.PaymentBridgeChannel
import com.haimingsun.meiqiu.tracker.TrackerBleChannel
import io.flutter.plugin.common.MethodChannel
import com.haimingsun.meiqiu.webrtc.NetworkChangeChannel
import com.haimingsun.meiqiu.webrtc.WebrtcLiveBridge
import com.haimingsun.meiqiu.webrtc.WebrtcPlaybackBridge
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterShellArgs

@Suppress("DEPRECATION")
class MainActivity : FlutterActivity() {
    private var wifiNetworkChannel: WifiNetworkChannel? = null
    private var webrtcLiveBridge: WebrtcLiveBridge? = null
    private var webrtcPlaybackBridge: WebrtcPlaybackBridge? = null
    private var networkChangeChannel: NetworkChangeChannel? = null
    private var nativeAmapViewFactory: NativeAmapViewFactory? = null
    private var nativeAmapPreloader: NativeAmapPreloader? = null
    private var paymentBridgeChannel: PaymentBridgeChannel? = null
    private var happyTimeComposeChannel: HappyTimeComposeChannel? = null
    private var inviteLinkChannel: InviteLinkChannel? = null
    private var trackerBleChannel: TrackerBleChannel? = null
    private var blePermissionChannel: BlePermissionChannel? = null
    private var cameraPermissionChannel: CameraPermissionChannel? = null
    private var navFeedbackChannel: NavFeedbackChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // 冷启动窗口的退出动画：换成纯淡出，不位移、不缩放。
        //
        // Android 12+ 的系统启动窗口（`windowSplashScreenBackground`，见
        // `values-v31/styles.xml`）由系统在 Flutter 首帧前绘制。首开不再展示独立
        // 启动流程：系统图标已隐藏，底色 `launch_canvas`(#EFF0F4) 与进入 App 的
        // 背景图顶部同色，再淡出到 Flutter 首帧。
        //
        // 只在 API 31+ 注册：低版本没有系统 SplashScreen，启动窗口仍是传统
        // `windowBackground`（`drawable/launch_background.xml`）。
        // `installSplashScreen()` 必须在 `super.onCreate` 之前调用。
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            installSplashScreen().setOnExitAnimationListener { provider ->
                provider.view
                    .animate()
                    .alpha(0f)
                    .setDuration(SPLASH_EXIT_FADE_MILLIS)
                    .setInterpolator(DecelerateInterpolator())
                    .withEndAction { provider.remove() }
                    .start()
            }
        }
        intent?.removeExtra(FlutterShellArgs.ARG_KEY_START_PAUSED)
        super.onCreate(savedInstanceState)
    }

    override fun getFlutterShellArgs(): FlutterShellArgs {
        return super.getFlutterShellArgs().apply {
            remove(FlutterShellArgs.ARG_START_PAUSED)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // 协议同意标记：直接写原生 SharedPreferences。
        //
        // shared_preferences 2.5.x 的 Pigeon 生成类在 release 下缺方法
        // （`NoSuchMethodError: ...SharedPreferencesApiRegistrar.getAll`），Dart 侧读不到
        // 标记、每次冷启动都重弹协议；登录态等其他数据都在，唯独这个 bool 读失败。
        // 原生通道不经过插件 Pigeon，覆盖安装时标记随 data 目录保留。
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.haimingsun.meiqiu/consent",
        ).setMethodCallHandler { call, result ->
            val prefs =
                getSharedPreferences("furball_consent", Context.MODE_PRIVATE)
            when (call.method) {
                "hasAccepted" ->
                    result.success(prefs.getBoolean("accepted_v1", false))
                "accept" -> {
                    prefs.edit().putBoolean("accepted_v1", true).apply()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        SecureSessionChannel(applicationContext).register(
            flutterEngine.dartExecutor.binaryMessenger,
        )
        ApiLogChannel().register(flutterEngine.dartExecutor.binaryMessenger)
        // 网络变化（Wi-Fi ↔ 蜂窝）：清共享 MQTT 连接 + 通知 Dart 重建播放器，
        // 否则切网络后信令连接半开，设备会话卡在 JOINED 等不到 offer。
        networkChangeChannel = NetworkChangeChannel(applicationContext).also {
            it.register(flutterEngine.dartExecutor.binaryMessenger)
        }
        paymentBridgeChannel = PaymentBridgeChannel(this).also {
            it.setActivity(this)
            it.register(flutterEngine.dartExecutor.binaryMessenger)
        }
        happyTimeComposeChannel =
            HappyTimeComposeChannel(applicationContext).also {
                it.register(flutterEngine.dartExecutor.binaryMessenger)
            }
        inviteLinkChannel = InviteLinkChannel(this).also {
            it.register(flutterEngine.dartExecutor.binaryMessenger)
        }
        // 几米宠物定位器：只负责连接/指令/上报，扫描统一由 Flutter 侧负责。
        trackerBleChannel = TrackerBleChannel(applicationContext).also {
            it.register(flutterEngine.dartExecutor.binaryMessenger)
        }
        AppChannelChannel.register(
            flutterEngine.dartExecutor.binaryMessenger,
            applicationContext,
        )
        navFeedbackChannel =
            NavFeedbackChannel(applicationContext).also {
                it.register(flutterEngine.dartExecutor.binaryMessenger)
            }
        // 相机权限：扫码页进入前先查一次，未授权时不挂相机（避免反复闪）；
        // 2026-12-03 起还负责拉起系统授权框（requestPermissions 需要 Activity）。
        cameraPermissionChannel = CameraPermissionChannel(this, applicationContext).also {
            it.register(flutterEngine.dartExecutor.binaryMessenger)
        }
        // 蓝牙权限：附近设备页进入时主动申请，并按「缺附近设备 / 缺位置」给不同文案。
        blePermissionChannel = BlePermissionChannel(this, applicationContext).also {
            it.register(flutterEngine.dartExecutor.binaryMessenger)
        }
        wifiNetworkChannel = WifiNetworkChannel(this).also {
            it.register(flutterEngine.dartExecutor.binaryMessenger)
        }
        val bridge = WebrtcLiveBridge(applicationContext)
        bridge.onAttachedToActivity(this)
        bridge.register(
            flutterEngine.dartExecutor.binaryMessenger,
            flutterEngine.platformViewsController.registry,
        )
        webrtcLiveBridge = bridge

        // 录像点播与实时直播完全独立：独立的通道与播放器，互不影响。
        val playbackBridge = WebrtcPlaybackBridge(applicationContext)
        playbackBridge.register(
            flutterEngine.dartExecutor.binaryMessenger,
            flutterEngine.platformViewsController.registry,
        )
        webrtcPlaybackBridge = playbackBridge

        nativeAmapViewFactory = NativeAmapViewFactory(
            messenger = flutterEngine.dartExecutor.binaryMessenger,
            lifecycleOwner = this,
        ).also { factory ->
            flutterEngine.platformViewsController.registry.registerViewFactory(
                "native_amap_view",
                factory,
            )
        }

        nativeAmapPreloader = NativeAmapPreloader(
            context = this,
            messenger = flutterEngine.dartExecutor.binaryMessenger,
        ).also { preloader ->
            // 首次安装直接进入毛球小屋时，运动健康地图是进程内第一个使用
            // 高德 SDK 的地方；必须在 Flutter 首帧前完成 SDK 初始化与隐私
            // 声明，否则第一张地图会因隐私校验失败而灰屏。
            preloader.warmUp()
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        inviteLinkChannel?.onNewIntent(intent)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (cameraPermissionChannel?.onRequestPermissionsResult(requestCode) == true) return
        if (blePermissionChannel?.onRequestPermissionsResult(requestCode) == true) return
        val bridge = webrtcLiveBridge
        if (bridge != null &&
            bridge.onTalkPermissionResult(requestCode, permissions, grantResults)
        ) {
            return
        }
        if (wifiNetworkChannel?.onRequestPermissionsResult(
                requestCode,
                grantResults,
            ) == true
        ) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onDestroy() {
        webrtcLiveBridge?.onDetachedFromActivity()
        webrtcLiveBridge?.dispose()
        webrtcLiveBridge = null
        webrtcPlaybackBridge?.dispose()
        webrtcPlaybackBridge = null
        nativeAmapPreloader?.dispose()
        nativeAmapPreloader = null
        paymentBridgeChannel?.dispose()
        paymentBridgeChannel = null
        happyTimeComposeChannel?.dispose()
        happyTimeComposeChannel = null
        inviteLinkChannel = null
        navFeedbackChannel?.dispose()
        navFeedbackChannel = null
        nativeAmapViewFactory = null
        super.onDestroy()
    }

    private companion object {
        /** 启动窗口退出淡出的时长（毫秒）：比系统默认的滑出短、比一帧长，够看清又不拖沓。 */
        const val SPLASH_EXIT_FADE_MILLIS = 220L
    }
}
