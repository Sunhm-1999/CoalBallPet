package com.haimingsun.meiqiu

import android.content.Context
import android.media.AudioAttributes
import android.media.SoundPool
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

/**
 * 播放底部导航切换的短促点击音。
 *
 * 点击音只有约 55ms，用 SoundPool 预加载并允许最多 3 路同时播放（快速连点 Tab
 * 时不会互相截断）。Dart 侧在原生通道不可用时回退到系统点击音。
 */
internal class NavFeedbackChannel(context: Context) :
    MethodChannel.MethodCallHandler {
    private val appContext = context.applicationContext
    private val soundPool =
        SoundPool.Builder()
            .setMaxStreams(3)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            .build()
    private var methodChannel: MethodChannel? = null
    private var switchSoundId = 0
    private var switchSoundReady = false

    fun register(messenger: BinaryMessenger) {
        methodChannel =
            MethodChannel(messenger, CHANNEL_NAME).also {
                it.setMethodCallHandler(this)
            }
        soundPool.setOnLoadCompleteListener { _, sampleId, status ->
            if (sampleId == switchSoundId) {
                switchSoundReady = status == 0
            }
        }
        loadSwitchSound()
    }

    private fun loadSwitchSound() {
        switchSoundReady = false
        switchSoundId =
            try {
                // SoundPool 不能直接读取压缩 APK asset；先把 5KB 的 wav 落到缓存。
                val target = File(appContext.cacheDir, "nav_tab_switch.wav")
                appContext.assets.open("flutter_assets/$SOUND_ASSET").use { input ->
                    target.outputStream().use { output -> input.copyTo(output) }
                }
                soundPool.load(target.absolutePath, 1)
            } catch (_: IOException) {
                0
            }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "playSwitchSound") {
            result.notImplemented()
            return
        }
        val soundId = switchSoundId
        if (soundId == 0 || !switchSoundReady) {
            result.success(false)
            return
        }
        val played = soundPool.play(soundId, 1f, 1f, 1, 0, 1f) != 0
        result.success(played)
    }

    fun dispose() {
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        soundPool.release()
    }

    private companion object {
        const val CHANNEL_NAME = "furball_home/nav_feedback"
        const val SOUND_ASSET = "assets/audio/nav_tab_switch.wav"
    }
}
