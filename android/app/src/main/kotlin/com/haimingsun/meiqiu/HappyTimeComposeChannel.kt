package com.haimingsun.meiqiu

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.RectF
import android.graphics.Typeface
import android.media.MediaCodec
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.media.MediaMuxer
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.media3.common.C
import androidx.media3.common.Effect
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.ChannelMixingAudioProcessor
import androidx.media3.common.audio.ChannelMixingMatrix
import androidx.media3.effect.BitmapOverlay
import androidx.media3.effect.OverlayEffect
import androidx.media3.effect.Presentation
import androidx.media3.effect.StaticOverlaySettings
import androidx.media3.transformer.Composition
import androidx.media3.transformer.DefaultEncoderFactory
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.EditedMediaItemSequence
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import androidx.media3.transformer.VideoEncoderSettings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.RandomAccessFile
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.nio.ByteBuffer
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import kotlin.math.min

/**
 * 快乐时光 Android 原生合成桥。
 *
 * 使用 Media3 Transformer 将素材视频拼接，并把音频素材作为循环背景音
 * 叠加；输入先落到本地缓存，完成后把本地 MP4 路径回传 Dart。
 */
class HappyTimeComposeChannel(
    private val context: Context,
) : MethodChannel.MethodCallHandler {
    companion object {
        private const val CHANNEL_NAME = "furball_home/happy_time_compose"

        /** 拼接进度事件通道（0~100 的整数百分比）。 */
        private const val PROGRESS_CHANNEL_NAME = "furball_home/happy_time_compose_progress"

        private const val TAG = "HappyTimeCompose"

        /** fMP4 时长解析最大文件体积，超过则放弃解析（保持原失败行为）。 */
        private const val MAX_FRAGMENTED_MP4_PARSE_BYTES = 128L * 1024 * 1024

        /** 单个 moof 盒子的最大体积，防止异常文件导致大内存分配。 */
        private const val MAX_FRAGMENT_BOX_BYTES = 4 * 1024 * 1024

        /** 单个 trun 的最大样本数，防止异常文件导致超长循环。 */
        private const val MAX_TRUN_SAMPLES = 1_000_000

        /** 输出视频码率下限/上限/兜底（bps），避免重编码相对源素材膨胀。 */
        private const val MIN_VIDEO_BITRATE = 500_000L
        private const val MAX_VIDEO_BITRATE = 2_500_000L
        private const val DEFAULT_VIDEO_BITRATE = 2_000_000

        /** 输入缓存：文件最长保留时长与总容量上限，超限时删除最旧文件。 */
        private const val INPUT_CACHE_MAX_AGE_MS = 3L * 24 * 60 * 60 * 1000
        private const val INPUT_CACHE_MAX_BYTES = 512L * 1024 * 1024

        /** 输入并行下载线程数。 */
        private const val DOWNLOAD_THREAD_COUNT = 4

        /** 拼接进度轮询间隔。 */
        private const val PROGRESS_POLL_INTERVAL_MS = 500L

        /** 模板装饰画布尺寸：素材尺寸探测失败时的兜底（720p）。 */
        private const val DEFAULT_CANVAS_WIDTH = 1280
        private const val DEFAULT_CANVAS_HEIGHT = 720

        /** 模板装饰画布上限：超过时降级到 720p，避免超大位图内存峰值。 */
        private const val MAX_CANVAS_PIXELS = 1920L * 1080L
    }

    private data class LocalMediaInputs(
        val paths: List<String>,
    )

    private var busy = false
    private val mainHandler = Handler(Looper.getMainLooper())
    private val thumbnailExecutor: ExecutorService =
        Executors.newSingleThreadExecutor()
    private val composeExecutor: ExecutorService =
        Executors.newSingleThreadExecutor()
    private val downloadExecutor: ExecutorService =
        Executors.newFixedThreadPool(DOWNLOAD_THREAD_COUNT)

    private var progressEventSink: EventChannel.EventSink? = null
    private var activeTransformer: Transformer? = null
    private var exportRunning = false
    private val progressRunnable =
        object : Runnable {
            override fun run() {
                if (!exportRunning) return
                val transformer = activeTransformer
                val sink = progressEventSink
                if (transformer != null && sink != null) {
                    val holder = ProgressHolder()
                    if (transformer.getProgress(holder) == Transformer.PROGRESS_STATE_AVAILABLE) {
                        sink.success(holder.progress)
                    }
                }
                mainHandler.postDelayed(this, PROGRESS_POLL_INTERVAL_MS)
            }
        }

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL_NAME).setMethodCallHandler(this)
        EventChannel(messenger, PROGRESS_CHANNEL_NAME).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    progressEventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    progressEventSink = null
                }
            },
        )
    }

    fun dispose() {
        exportRunning = false
        mainHandler.removeCallbacks(progressRunnable)
        progressEventSink = null
        activeTransformer = null
        thumbnailExecutor.shutdown()
        composeExecutor.shutdown()
        downloadExecutor.shutdown()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "composeHappyTime" -> handleCompose(call, result)
            "extractVideoThumbnail" -> handleExtractThumbnail(call, result)
            "prepareVideo" -> handlePrepareVideo(call, result)
            else -> result.notImplemented()
        }
    }

    private fun handleCompose(call: MethodCall, result: MethodChannel.Result) {
        if (busy) {
            result.error(
                "compose_busy",
                "Happy time composition is already in progress.",
                null,
            )
            return
        }
        val videoUrls =
            call.argument<List<String>>("videoUrls").orEmpty().filter { it.isNotBlank() }
        val audioUrls =
            call.argument<List<String>>("audioUrls").orEmpty().filter { it.isNotBlank() }
        // 选中的视频模板 id（daily/film/album）；空串 = 不套模板（纯拼接 + BGM）。
        val templateCode = call.argument<String>("templateCode").orEmpty().trim()
        if (videoUrls.isEmpty()) {
            result.error("invalid_args", "At least one video URL is required.", null)
            return
        }
        Log.i(
            TAG,
            "Compose start videos=$videoUrls audioUrls=$audioUrls template='$templateCode'",
        )

        busy = true
        try {
            val outputName = call.argument<String>("outputName") ?: "happy_time"
            val outputDir = File(context.cacheDir, "happy_time").apply { mkdirs() }
            val outputFile =
                File(outputDir, "${outputName}_${System.currentTimeMillis()}.mp4")
            composeExecutor.execute {
                try {
                    val videoInputs =
                        prepareLocalMedia(videoUrls, "video")
                    val audioInputs =
                        prepareLocalMedia(audioUrls, "audio")
                    val localVideoPaths = videoInputs.paths
                    val localAudioPaths = audioInputs.paths
                    // 素材可能是 mvhd duration=0 的分片 MP4，Media3 无法获知时长，
                    // 需要先探测真实时长，供合成时作为裁剪终点（见 buildComposition）。
                    val videoDurationsMs = localVideoPaths.map { probeDurationMs(it) }
                    val audioDurationsMs = localAudioPaths.map { probeDurationMs(it) }
                    // 输出码率对齐源素材，避免重编码默认码率导致体积膨胀。
                    val videoBitrate =
                        resolveVideoBitrate(localVideoPaths, videoDurationsMs)
                    // 模板装饰画布：优先取首段素材真实分辨率，探测失败兜底 720p；
                    // 不套模板时整幅装饰位图都不会创建（保持既有纯拼接行为）。
                    val templateDecoration =
                        if (templateCode.isEmpty()) {
                            null
                        } else {
                            val canvasSize =
                                probeVideoSize(localVideoPaths.firstOrNull())
                                    ?: (DEFAULT_CANVAS_WIDTH to DEFAULT_CANVAS_HEIGHT)
                            buildTemplateDecoration(
                                templateCode,
                                canvasSize.first,
                                canvasSize.second,
                            )
                        }
                    Log.i(
                        TAG,
                        "Compose input durations video=$videoDurationsMs " +
                            "audio=$audioDurationsMs videoBitrate=$videoBitrate " +
                            "templateDecoration=${templateDecoration != null}",
                    )
                    mainHandler.post {
                        try {
                            startExport(
                                videoPaths = localVideoPaths,
                                audioPaths = localAudioPaths,
                                videoDurationsMs = videoDurationsMs,
                                audioDurationsMs = audioDurationsMs,
                                videoBitrate = videoBitrate,
                                templateDecoration = templateDecoration,
                                outputFile = outputFile,
                                result = result,
                            )
                        } catch (error: Throwable) {
                            busy = false
                            outputFile.delete()
                            Log.e(TAG, "Compose start failed", error)
                            result.error(
                                "compose_failed",
                                error.message ?: "Happy time composition failed.",
                                error.toString(),
                            )
                        }
                    }
                } catch (error: Throwable) {
                    mainHandler.post {
                        busy = false
                        outputFile.delete()
                        Log.e(TAG, "Compose input preparation failed", error)
                        result.error(
                            "compose_failed",
                            error.message ?: "Compose input preparation failed.",
                            error.toString(),
                        )
                    }
                }
            }
        } catch (error: Throwable) {
            busy = false
            result.error(
                "compose_failed",
                error.message ?: "Happy time composition failed.",
                error.toString(),
            )
        }
    }

    private fun startExport(
        videoPaths: List<String>,
        audioPaths: List<String>,
        videoDurationsMs: List<Long>,
        audioDurationsMs: List<Long>,
        videoBitrate: Int,
        templateDecoration: TemplateDecoration?,
        outputFile: File,
        result: MethodChannel.Result,
    ) {
        val composition =
            buildComposition(
                videoPaths,
                audioPaths,
                videoDurationsMs,
                audioDurationsMs,
                templateDecoration,
            )
        val encoderFactory =
            DefaultEncoderFactory.Builder(context)
                .setRequestedVideoEncoderSettings(
                    VideoEncoderSettings.Builder()
                        .setBitrate(videoBitrate)
                        .build(),
                )
                .build()
        val transformer =
            Transformer.Builder(context)
                .setEncoderFactory(encoderFactory)
                .addListener(
                    object : Transformer.Listener {
                        override fun onCompleted(
                            composition: Composition,
                            exportResult: ExportResult,
                        ) {
                            busy = false
                            stopProgressReporting(100)
                            val durationMs =
                                exportResult.approximateDurationMs.takeIf { it > 0L }
                                    ?: readDurationMs(outputFile)
                            result.success(
                                mapOf(
                                    "videoPath" to outputFile.absolutePath,
                                    "durationMs" to durationMs,
                                    "fileSize" to outputFile.length(),
                                ),
                            )
                        }

                        override fun onError(
                            composition: Composition,
                            exportResult: ExportResult,
                            exportException: ExportException,
                        ) {
                            busy = false
                            stopProgressReporting(0)
                            outputFile.delete()
                            Log.e(TAG, "Compose failed", exportException)
                            result.error(
                                "compose_failed",
                                exportException.message
                                    ?: "Happy time composition failed.",
                                exportException.cause?.toString()
                                    ?: exportException.toString(),
                            )
                        }
                    },
                )
                .setVideoMimeType(MimeTypes.VIDEO_H264)
                .setAudioMimeType(MimeTypes.AUDIO_AAC)
                .setUsePlatformDiagnostics(false)
                .build()
        activeTransformer = transformer
        exportRunning = true
        mainHandler.post(progressRunnable)
        transformer.start(composition, outputFile.absolutePath)
    }

    /** 停止进度轮询，并发送收尾进度（100=成功，0=失败）。 */
    private fun stopProgressReporting(finalProgress: Int) {
        exportRunning = false
        activeTransformer = null
        mainHandler.removeCallbacks(progressRunnable)
        progressEventSink?.success(finalProgress)
    }

    /**
     * 输出视频码率（bps）：取素材中最高平均码率，并夹在
     * [MIN_VIDEO_BITRATE] ~ [MAX_VIDEO_BITRATE] 之间，避免重编码体积膨胀。
     */
    private fun resolveVideoBitrate(paths: List<String>, durationsMs: List<Long>): Int {
        var maxBitrate = 0L
        for ((index, path) in paths.withIndex()) {
            val file = File(path)
            val duration = durationsMs.getOrNull(index) ?: 0L
            if (!file.exists() || duration <= 0L) continue
            val bitrate = file.length() * 8L * 1000L / duration
            if (bitrate > maxBitrate) maxBitrate = bitrate
        }
        if (maxBitrate <= 0L) return DEFAULT_VIDEO_BITRATE
        return maxBitrate.coerceIn(MIN_VIDEO_BITRATE, MAX_VIDEO_BITRATE).toInt()
    }

    /**
     * 把网络素材落到本地缓存：按 URL 路径（不含签名 query）做缓存键，
     * 命中缓存直接复用，未命中并行下载（先写 .part 再原子改名，避免残留半包）。
     * 输入缓存用后不再删除，由 [trimInputCache] 控制容量。
     */
    private fun prepareLocalMedia(
        urls: List<String>,
        kind: String,
    ): LocalMediaInputs {
        if (urls.isEmpty()) return LocalMediaInputs(emptyList())
        val localPaths = arrayOfNulls<String>(urls.size)
        val downloads = mutableListOf<Pair<Int, String>>()
        urls.forEachIndexed { index, url ->
            val localFile = File(url)
            if (localFile.exists()) {
                localPaths[index] =
                    maybeNormalizeVideo(localFile, localFile.absolutePath, kind).absolutePath
                return@forEachIndexed
            }
            val uri = Uri.parse(url)
            when (uri.scheme) {
                "file" -> {
                    val path = uri.path
                    if (path == null || File(path).exists().not()) {
                        throw IllegalStateException("Video file does not exist: $url")
                    }
                    localPaths[index] =
                        maybeNormalizeVideo(File(path), path, kind).absolutePath
                }
                "content" -> localPaths[index] = url
                else -> {
                    val target = cacheFileFor(url, kind)
                    if (target.exists() && target.length() > 0L) {
                        localPaths[index] =
                            maybeNormalizeVideo(target, target.absolutePath, kind).absolutePath
                    } else {
                        downloads.add(index to url)
                    }
                }
            }
        }
        if (downloads.isNotEmpty()) {
            val futures =
                downloads.map { (index, url) ->
                    downloadExecutor.submit<Pair<Int, File?>> {
                        index to downloadVideo(url, cacheFileFor(url, kind))
                    }
                }
            for ((taskIndex, future) in futures.withIndex()) {
                val url = downloads[taskIndex].second
                val downloaded =
                    try {
                        future.get()
                    } catch (error: Exception) {
                        throw IllegalStateException(
                            "Failed to download $kind $taskIndex from $url",
                            error,
                        )
                    }
                if (downloaded == null) {
                    throw IllegalStateException(
                        "Failed to download $kind $taskIndex from $url",
                    )
                }
                val downloadedFile = downloaded.second
                if (downloadedFile == null) {
                    throw IllegalStateException(
                        "Failed to download $kind $taskIndex from $url",
                    )
                }
                localPaths[downloaded.first] =
                    maybeNormalizeVideo(
                        downloadedFile,
                        downloadedFile.absolutePath,
                        kind,
                    ).absolutePath
            }
            trimInputCache()
        }
        return LocalMediaInputs(localPaths.filterNotNull())
    }

    /** 按 URL 路径（不含签名 query）生成输入缓存文件。 */
    private fun cacheFileFor(url: String, kind: String): File {
        val inputDir = File(context.cacheDir, "happy_time_inputs").apply { mkdirs() }
        val path = Uri.parse(url).path ?: url
        val digest = MessageDigest.getInstance("MD5").digest(path.toByteArray(Charsets.UTF_8))
        val hash = digest.joinToString("") { "%02x".format(it) }
        val extension =
            when {
                path.endsWith(".mp3", ignoreCase = true) -> ".mp3"
                path.endsWith(".m4a", ignoreCase = true) -> ".m4a"
                else -> if (kind == "audio") ".mp3" else ".mp4"
            }
        return File(inputDir, "cache_${hash}$extension")
    }

    /** 清理输入缓存：清除超龄文件与残留 .part，容量超限时删除最旧文件。 */
    private fun trimInputCache() {
        val inputDir = File(context.cacheDir, "happy_time_inputs")
        val files = inputDir.listFiles()?.filter { it.isFile } ?: return
        val now = System.currentTimeMillis()
        for (file in files) {
            if (file.name.contains(".part")) {
                file.delete()
            } else if (now - file.lastModified() > INPUT_CACHE_MAX_AGE_MS) {
                file.delete()
            }
        }
        val remaining = inputDir.listFiles()?.filter { it.isFile } ?: return
        if (remaining.isEmpty()) return
        var total = remaining.sumOf { it.length() }
        if (total <= INPUT_CACHE_MAX_BYTES) return
        for (file in remaining.sortedBy { it.lastModified() }) {
            if (total <= INPUT_CACHE_MAX_BYTES) break
            total -= file.length()
            file.delete()
        }
    }

    /**
     * 素材归一化（B4）：分片 MP4（moof/mdat 结构、mvhd duration=0）对 Media3
     * 时长未知且解封装开销大；命中归一化缓存直接复用，否则手动解析片段
     * 样本并重封装为标准 MP4（不解码、不损失画质）。归一化失败时回退
     * 原始文件（裁剪兜底仍生效）。
     *
     * 云回看素材是 mvhd duration=0、无 mehd、stbl 为空的纯分片 MP4：平台
     * [MediaExtractor] 读不出任何样本（输出为空 mdat），Media3 的
     * FragmentedMp4Extractor 也会把盒头当样本错读；手动按盒结构解析
     * 可稳定还原全部样本（本项目时长探测 parseFragmentedMp4DurationMs
     * 已在同结构文件上验证）。
     */
    private fun maybeNormalizeVideo(
        file: File,
        cacheKeySource: String,
        kind: String,
    ): File {
        if (kind != "video") return file
        val normalized = normalizedFileFor(cacheKeySource, file)
        if (normalized.exists() && normalized.length() > 0L) return normalized
        if (!isFragmentedMp4(file)) return file
        return normalizeToStandardMp4(file, normalized) ?: file
    }

    /**
     * 按源文件本地路径与文件长度、修改时间生成归一化缓存文件；
     * 源文件变化时缓存键失效，避免复用陈旧内容。本地路径对同一素材稳定
     * （下载缓存按 URL 路径命名，签名 query 不参与键值）。
     */
    private fun normalizedFileFor(cacheKeySource: String, source: File): File {
        val inputDir = File(context.cacheDir, "happy_time_inputs").apply { mkdirs() }
        val identity = "v2|$cacheKeySource|${source.length()}|${source.lastModified()}"
        val digest =
            MessageDigest.getInstance("MD5")
                .digest(identity.toByteArray(Charsets.UTF_8))
        val hash = digest.joinToString("") { "%02x".format(it) }
        return File(inputDir, "normalized_${hash}.mp4")
    }

    /**
     * 判断文件是否为分片 MP4：顶层出现 moof 盒子，或 moov 内含 mvex。
     * 仅扫描盒头，不读取样本数据。
     */
    private fun isFragmentedMp4(file: File): Boolean {
        return try {
            RandomAccessFile(file, "r").use { raf ->
                val length = raf.length()
                var position = 0L
                while (position + 8L <= length) {
                    raf.seek(position)
                    val header = ByteArray(16)
                    if (!readFully(raf, header, 8)) return false
                    var size = readUInt32(header, 0)
                    var headerSize = 8L
                    if (size == 1L) {
                        if (!readFully(raf, header, 16)) return false
                        size = readUInt64(header, 8)
                        headerSize = 16L
                    } else if (size == 0L) {
                        size = length - position
                    }
                    if (size < headerSize || position + size > length) return false
                    when (fourCc(header, 4)) {
                        "moof" -> return true
                        "moov" -> {
                            val moovSize = (size - headerSize).toInt()
                            if (moovSize > MAX_FRAGMENT_BOX_BYTES) return false
                            val moov = ByteArray(moovSize)
                            if (!readFully(raf, moov, moovSize)) return false
                            return moovContainsMvex(moov)
                        }
                    }
                    position += size
                }
                false
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun moovContainsMvex(moov: ByteArray): Boolean {
        var position = 0
        while (position + 8 <= moov.size) {
            val size = readUInt32(moov, position).toInt()
            if (size < 8 || position + size > moov.size) break
            if (fourCc(moov, position + 4) == "mvex") return true
            position += size
        }
        return false
    }

    /**
     * 样本拷贝式重封装：手动解析分片 MP4（moof/traf/trun）的样本表，
     * 用 [MediaMuxer] 输出为标准 MP4（mvhd 含真实时长、首帧时间归零）。
     *
     * 云回看素材是 mvhd duration=0、无 mehd、stbl 为空的纯分片 MP4：平台
     * [MediaExtractor] 读不出任何样本（输出为空 mdat），Media3 的
     * FragmentedMp4Extractor 也会把盒头当作样本错读；手动按盒结构解析
     * 可稳定还原全部样本（本项目时长探测 parseFragmentedMp4DurationMs
     * 已在同结构文件上验证）。成功返回结果文件，失败返回 null
     * （调用方回退原始文件）。
     */
    private fun normalizeToStandardMp4(source: File, target: File): File? {
        val part = File(target.absolutePath + ".part")
        var muxer: MediaMuxer? = null
        var result: File? = null
        try {
            RandomAccessFile(source, "r").use { raf ->
                val parsed = parseFragmentedMp4Samples(raf)
                if (parsed.isNullOrEmpty()) return null
                // 云端素材尾部可能缺最后一个分片的 mdat（截断），
                // 越界样本直接丢弃，只重封装完整样本。
                val length = raf.length()
                val samples = parsed.filter { it.offset >= 0 && it.offset + it.size <= length }
                if (samples.isEmpty()) return null
                val format = buildRemuxMediaFormat(raf) ?: return null
                part.delete()
                muxer = MediaMuxer(part.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
                val trackIndex = muxer.addTrack(format)
                muxer.start()
                val baseTimeUs = samples.minOf { it.timeUs }
                val info = MediaCodec.BufferInfo()
                val buffer = ByteBuffer.allocate(samples.maxOf { it.size })
                for (sample in samples) {
                    raf.seek(sample.offset)
                    buffer.clear()
                    buffer.limit(sample.size)
                    var total = 0
                    while (total < sample.size) {
                        val read = raf.read(buffer.array(), total, sample.size - total)
                        if (read <= 0) {
                            throw IllegalStateException("Unexpected EOF at sample ${sample.offset}")
                        }
                        total += read
                    }
                    info.offset = 0
                    info.size = sample.size
                    info.presentationTimeUs = sample.timeUs - baseTimeUs
                    info.flags = if (sample.sync) MediaCodec.BUFFER_FLAG_KEY_FRAME else 0
                    muxer.writeSampleData(trackIndex, buffer, info)
                }
                muxer.stop()
                muxer.release()
                muxer = null
                if (part.length() == 0L) {
                    part.delete()
                } else {
                    target.delete()
                    // 改名失败时直接使用 .part（内容完整，下次制作会重新归一化）。
                    result = if (part.renameTo(target)) target else part
                }
            }
        } catch (error: Exception) {
            Log.w(TAG, "Remux failed for ${source.name}", error)
        } finally {
            runCatching { muxer?.release() }
            if (result == null) part.delete()
        }
        return result
    }

    /** 单个分片样本：绝对文件偏移、大小、展示时间（µs）与关键帧标记。 */
    private data class FragmentedMp4Sample(
        val offset: Long,
        val size: Int,
        val timeUs: Long,
        val sync: Boolean,
    )

    /** moov 中与重封装相关的元数据。 */
    private data class FragmentedMoovMetadata(
        val movieTimescale: Long,
        val videoTrackId: Long,
        val videoTimescale: Long,
        val trexDefaultDuration: Long,
        val trexDefaultSize: Long,
        val trexDefaultFlags: Long,
    )

    /**
     * 手动解析分片 MP4 的视频轨道样本表：遍历 moov（mvhd/trak/mdia/mdhd/
     * minf/stbl/stsd + mvex/trex）与全部 moof（traf/tfhd/tfdt/trun），
     * 按 default-base-is-moof 计算样本绝对偏移，累计解码时间戳。
     * 解析失败返回 null；无视频样本返回空列表。
     */
    private fun parseFragmentedMp4Samples(raf: RandomAccessFile): List<FragmentedMp4Sample>? {
        return try {
            val length = raf.length()
            var videoTrackId = -1L
            var videoTimescale = 1000L
            var trexDefaultDuration = 0L
            var trexDefaultSize = 0L
            var trexDefaultFlags = 0L
            val samples = mutableListOf<FragmentedMp4Sample>()
            var position = 0L
            while (position + 8L <= length) {
                raf.seek(position)
                val header = ByteArray(16)
                if (!readFully(raf, header, 8)) return null
                var size = readUInt32(header, 0)
                var headerSize = 8L
                if (size == 1L) {
                    if (!readFully(raf, header, 16)) return null
                    size = readUInt64(header, 8)
                    headerSize = 16L
                } else if (size == 0L) {
                    size = length - position
                }
                if (size < headerSize || position + size > length) return null
                val payloadSize = (size - headerSize).toInt()
                if (payloadSize > MAX_FRAGMENT_BOX_BYTES) return null
                when (fourCc(header, 4)) {
                    "moov" -> {
                        val moov = ByteArray(payloadSize)
                        if (!readFully(raf, moov, payloadSize)) return null
                        val metadata = parseRemuxMoovMetadata(moov) ?: return null
                        videoTrackId = metadata.videoTrackId
                        videoTimescale = metadata.videoTimescale
                        trexDefaultDuration = metadata.trexDefaultDuration
                        trexDefaultSize = metadata.trexDefaultSize
                        trexDefaultFlags = metadata.trexDefaultFlags
                    }
                    "moof" -> {
                        if (videoTrackId < 0L) return null
                        val moof = ByteArray(payloadSize)
                        if (!readFully(raf, moof, payloadSize)) return null
                        if (
                            !parseMoofSamples(
                                moof = moof,
                                // default-base-is-moof：基准是 moof 盒子本身
                                // （含 8 字节盒头）的起始位置。
                                moofPosition = position,
                                videoTrackId = videoTrackId,
                                videoTimescale = videoTimescale,
                                trexDefaultDuration = trexDefaultDuration,
                                trexDefaultSize = trexDefaultSize,
                                trexDefaultFlags = trexDefaultFlags,
                                samples = samples,
                            )
                        ) {
                            return null
                        }
                    }
                }
                position += size
            }
            if (samples.isEmpty()) return samples
            // 轨道时长未知时用解码时间戳排序兜底；正常分片已按序累积。
            samples.sortBy { it.timeUs }
            samples
        } catch (_: Exception) {
            null
        }
    }

    /**
     * 解析 moov：mvhd timescale、视频 trak 的轨道 id 与 mdhd timescale、
     * trex 默认值；找不到视频轨道返回 null。
     */
    private fun parseRemuxMoovMetadata(moov: ByteArray): FragmentedMoovMetadata? {
        var videoTrackId = -1L
        var videoTimescale = 0L
        var trexDefaultDuration = 0L
        var trexDefaultSize = 0L
        var trexDefaultFlags = 0L
        var position = 0
        while (position + 8 <= moov.size) {
            val size = readUInt32(moov, position).toInt()
            if (size < 8 || position + size > moov.size) break
            when (fourCc(moov, position + 4)) {
                "trak" -> {
                    val summary = parseTrakSummary(moov, position + 8, size - 8)
                    if (summary.third && videoTrackId < 0L) {
                        videoTrackId = summary.first
                        videoTimescale = summary.second
                    }
                }
                "mvex" -> {
                    val defaults = parseMvexDefaults(moov, position + 8, size - 8)
                    trexDefaultDuration = defaults.first
                    trexDefaultSize = defaults.second
                    trexDefaultFlags = defaults.third
                }
            }
            position += size
        }
        if (videoTrackId < 0L || videoTimescale <= 0L) return null
        return FragmentedMoovMetadata(
            movieTimescale = 1000L,
            videoTrackId = videoTrackId,
            videoTimescale = videoTimescale,
            trexDefaultDuration = trexDefaultDuration,
            trexDefaultSize = trexDefaultSize,
            trexDefaultFlags = trexDefaultFlags,
        )
    }

    /** 解析 trak：tkhd 轨道 id + mdia/mdhd timescale + hdlr 轨道类型。 */
    private fun parseTrakSummary(
        trak: ByteArray,
        payloadStart: Int,
        length: Int,
    ): Triple<Long, Long, Boolean> {
        var trackId = -1L
        var timescale = 0L
        var isVideo = false
        var position = payloadStart
        val end = payloadStart + length
        while (position + 8 <= end) {
            val size = readUInt32(trak, position).toInt()
            if (size < 8 || position + size > end) break
            when (fourCc(trak, position + 4)) {
                "tkhd" -> {
                    val version = trak[position + 8].toInt() and 0xFF
                    trackId =
                        if (version == 1) {
                            // tkhd v1: version/flags(4) + creation(8) + modification(8) + track_ID(4)
                            readUInt32(trak, position + 28)
                        } else {
                            // tkhd v0: version/flags(4) + creation(4) + modification(4) + track_ID(4)
                            readUInt32(trak, position + 20)
                        }
                }
                "mdia" -> {
                    val mdiaEnd = position + size
                    var mp = position + 8
                    while (mp + 8 <= mdiaEnd) {
                        val ms = readUInt32(trak, mp).toInt()
                        if (ms < 8 || mp + ms > mdiaEnd) break
                        when (fourCc(trak, mp + 4)) {
                            "mdhd" -> timescale = readTimescale(trak, mp + 8)
                            "hdlr" -> {
                                // hdlr: 8 头 + version/flags(4) + pre_defined(4) + handler_type(4)
                                if (mp + 20 <= mdiaEnd) {
                                    val handler =
                                        String(trak, mp + 16, 4, Charsets.ISO_8859_1)
                                    isVideo = handler == "vide"
                                }
                            }
                        }
                        mp += ms
                    }
                }
            }
            position += size
        }
        return Triple(trackId, timescale, isVideo)
    }

    /** 解析 mvex/trex：视频轨道的默认样本时长/大小/标志（无 trex 时为 0）。 */
    private fun parseMvexDefaults(
        mvex: ByteArray,
        payloadStart: Int,
        length: Int,
    ): Triple<Long, Long, Long> {
        var duration = 0L
        var size = 0L
        var flags = 0L
        var position = payloadStart
        val end = payloadStart + length
        while (position + 8 <= end) {
            val boxSize = readUInt32(mvex, position).toInt()
            if (boxSize < 8 || position + boxSize > end) break
            if (fourCc(mvex, position + 4) == "trex" && position + 32 <= end) {
                // trex: version/flags(4) + track_ID(4) + default_sample_description_index(4)
                //      + default_sample_duration(4) + default_sample_size(4) + default_sample_flags(4)
                duration = readUInt32(mvex, position + 20)
                size = readUInt32(mvex, position + 24)
                flags = readUInt32(mvex, position + 28)
            }
            position += boxSize
        }
        return Triple(duration, size, flags)
    }

    /**
     * 解析单个 moof 的样本：逐 traf 读 tfhd/tfdt/trun，按
     * `default-base-is-moof` 计算样本绝对偏移（样本偏移 = moof 起始 +
     * data_offset + 前序样本累计大小），累计解码时间并叠加 cto。
     * 结构异常返回 false。
     */
    private fun parseMoofSamples(
        moof: ByteArray,
        moofPosition: Long,
        videoTrackId: Long,
        videoTimescale: Long,
        trexDefaultDuration: Long,
        trexDefaultSize: Long,
        trexDefaultFlags: Long,
        samples: MutableList<FragmentedMp4Sample>,
    ): Boolean {
        var position = 0
        while (position + 8 <= moof.size) {
            val size = readUInt32(moof, position).toInt()
            if (size < 8 || position + size > moof.size) return false
            if (fourCc(moof, position + 4) != "traf") {
                position += size
                continue
            }
            val trafEnd = position + size
            var trackId = -1L
            var tfhdFlags = 0L
            var baseDataOffset = -1L
            var defaultDuration = trexDefaultDuration
            var defaultSize = trexDefaultSize
            var defaultFlags = trexDefaultFlags
            var tfdtDecodeTime = 0L
            var hasTfdt = false
            var dataOffset = 0L
            var firstSampleFlags = 0L
            var sampleCount = 0
            var trunFlags = 0L
            var trunPayload = 0
            var hasTrun = false
            var mp = position + 8
            while (mp + 8 <= trafEnd) {
                val boxSize = readUInt32(moof, mp).toInt()
                if (boxSize < 8 || mp + boxSize > trafEnd) return false
                when (fourCc(moof, mp + 4)) {
                    "tfhd" -> {
                        if (mp + 16 > trafEnd) return false
                        tfhdFlags = readUInt32(moof, mp + 8) and 0xFFFFFF
                        trackId = readUInt32(moof, mp + 12)
                        var offset = mp + 16
                        if (tfhdFlags and 0x1L != 0L) { // base-data-offset-present
                            if (offset + 8 > trafEnd) return false
                            baseDataOffset = readUInt64(moof, offset)
                            offset += 8
                        }
                        if (tfhdFlags and 0x2L != 0L) offset += 4 // sample-description-index
                        if (tfhdFlags and 0x8L != 0L) { // default-sample-duration
                            defaultDuration = readUInt32(moof, offset)
                            offset += 4
                        }
                        if (tfhdFlags and 0x10L != 0L) { // default-sample-size
                            defaultSize = readUInt32(moof, offset)
                            offset += 4
                        }
                        if (tfhdFlags and 0x20L != 0L) { // default-sample-flags
                            defaultFlags = readUInt32(moof, offset)
                            offset += 4
                        }
                    }
                    "tfdt" -> {
                        if (mp + 16 > trafEnd) return false
                        val version = moof[mp + 8].toInt() and 0xFF
                        tfdtDecodeTime =
                            if (version == 1) {
                                readUInt64(moof, mp + 12)
                            } else {
                                readUInt32(moof, mp + 12)
                            }
                        hasTfdt = true
                    }
                    "trun" -> {
                        if (mp + 16 > trafEnd) return false
                        val full = readUInt32(moof, mp + 8)
                        trunFlags = full and 0xFFFFFF
                        sampleCount = readUInt32(moof, mp + 12).toInt()
                        trunPayload = mp + 16
                        hasTrun = true
                    }
                }
                mp += boxSize
            }
            if (!hasTrun || trackId != videoTrackId) {
                position += size
                continue
            }
            if (tfhdFlags and 0x10000L != 0L) { // duration-is-empty
                position += size
                continue
            }
            if (sampleCount <= 0 || sampleCount > MAX_TRUN_SAMPLES) return false
            var offset = trunPayload
            val hasDataOffset = trunFlags and 0x1L != 0L
            val hasFirstSampleFlags = trunFlags and 0x4L != 0L
            val hasSampleDuration = trunFlags and 0x100L != 0L
            val hasSampleSize = trunFlags and 0x200L != 0L
            val hasSampleFlags = trunFlags and 0x400L != 0L
            val hasCto = trunFlags and 0x800L != 0L
            val firstDataOffset =
                if (hasDataOffset) {
                    readUInt32(moof, offset).also { offset += 4 }
                } else {
                    0L
                }
            if (hasFirstSampleFlags) {
                firstSampleFlags = readUInt32(moof, offset)
                offset += 4
            }
            // 每样本固定 12 字节上限（duration/size/flags/cto），防止越界读取异常文件。
            val perSampleBytes =
                (if (hasSampleDuration) 4 else 0) +
                    (if (hasSampleSize) 4 else 0) +
                    (if (hasSampleFlags) 4 else 0) +
                    (if (hasCto) 4 else 0)
            if (offset + sampleCount * perSampleBytes > moof.size) return false
            var sampleIndex = 0
            var sampleOffsetInFragment = firstDataOffset
            var runningDecodeTime = if (hasTfdt) tfdtDecodeTime else 0L
            while (sampleIndex < sampleCount) {
                val duration =
                    if (hasSampleDuration) {
                        readUInt32(moof, offset).also { offset += 4 }
                    } else {
                        defaultDuration
                    }
                val size =
                    if (hasSampleSize) {
                        readUInt32(moof, offset).also { offset += 4 }
                    } else {
                        defaultSize
                    }
                val flags =
                    if (hasSampleFlags) {
                        readUInt32(moof, offset).also { offset += 4 }
                    } else if (sampleIndex == 0 && hasFirstSampleFlags) {
                        firstSampleFlags
                    } else {
                        defaultFlags
                    }
                val compositionOffset =
                    if (hasCto) {
                        // 与 Media3 一致：cto 一律按有符号解析。
                        readInt32(moof, offset).toLong().also { offset += 4 }
                    } else {
                        0L
                    }
                if (size > 0L) {
                    val base =
                        if (baseDataOffset >= 0L) {
                            baseDataOffset
                        } else {
                            moofPosition
                        }
                    val absoluteOffset = base + sampleOffsetInFragment
                    val presentationTime =
                        (runningDecodeTime + compositionOffset) * 1_000_000L / videoTimescale
                    samples.add(
                        FragmentedMp4Sample(
                            offset = absoluteOffset,
                            size = size.toInt(),
                            timeUs = presentationTime,
                            sync = flags and 0x10000L == 0L,
                        ),
                    )
                    sampleOffsetInFragment += size
                }
                runningDecodeTime += duration
                sampleIndex++
            }
            position += size
        }
        return true
    }

    /**
     * 构建重封装输出的 MediaFormat：解析 stsd 中视频轨道的 avc1/avc3 条目，
     * 从 avcC 提取 SPS/PPS 拼成 csd-0（4 字节长度前缀，与 MediaExtractor
     * 输出一致）；宽高取自视频条目头。非 AVC 或解析失败返回 null。
     */
    private fun buildRemuxMediaFormat(raf: RandomAccessFile): MediaFormat? {
        return try {
            val length = raf.length()
            var position = 0L
            while (position + 8L <= length) {
                raf.seek(position)
                val header = ByteArray(16)
                if (!readFully(raf, header, 8)) return null
                var size = readUInt32(header, 0)
                var headerSize = 8L
                if (size == 1L) {
                    if (!readFully(raf, header, 16)) return null
                    size = readUInt64(header, 8)
                    headerSize = 16L
                } else if (size == 0L) {
                    size = length - position
                }
                if (size < headerSize || position + size > length) return null
                if (fourCc(header, 4) == "moov") {
                    val moovSize = (size - headerSize).toInt()
                    val moov = ByteArray(moovSize)
                    if (!readFully(raf, moov, moovSize)) return null
                    return parseAvcFormatFromMoov(moov)
                }
                position += size
            }
            null
        } catch (_: Exception) {
            null
        }
    }

    private fun parseAvcFormatFromMoov(moov: ByteArray): MediaFormat? {
        var position = 0
        while (position + 8 <= moov.size) {
            val size = readUInt32(moov, position).toInt()
            if (size < 8 || position + size > moov.size) break
            if (fourCc(moov, position + 4) == "trak") {
                val format = parseAvcFormatFromTrak(moov, position + 8, size - 8)
                if (format != null) return format
            }
            position += size
        }
        return null
    }

    private fun parseAvcFormatFromTrak(trak: ByteArray, payloadStart: Int, length: Int): MediaFormat? {
        var position = payloadStart
        val end = payloadStart + length
        while (position + 8 <= end) {
            val size = readUInt32(trak, position).toInt()
            if (size < 8 || position + size > end) break
            if (fourCc(trak, position + 4) == "mdia") {
                val mdiaEnd = position + size
                var mp = position + 8
                while (mp + 8 <= mdiaEnd) {
                    val ms = readUInt32(trak, mp).toInt()
                    if (ms < 8 || mp + ms > mdiaEnd) break
                    if (fourCc(trak, mp + 4) == "minf") {
                        val minfEnd = mp + ms
                        var xp = mp + 8
                        while (xp + 8 <= minfEnd) {
                            val xs = readUInt32(trak, xp).toInt()
                            if (xs < 8 || xp + xs > minfEnd) break
                            if (fourCc(trak, xp + 4) == "stbl") {
                                val stblEnd = xp + xs
                                var sp = xp + 8
                                while (sp + 8 <= stblEnd) {
                                    val ss = readUInt32(trak, sp).toInt()
                                    if (ss < 8 || sp + ss > stblEnd) break
                                    if (fourCc(trak, sp + 4) == "stsd") {
                                        return parseAvcFromStsd(trak, sp + 8, ss - 8)
                                    }
                                    sp += ss
                                }
                            }
                            xp += xs
                        }
                    }
                    mp += ms
                }
            }
            position += size
        }
        return null
    }

    private fun parseAvcFromStsd(stsd: ByteArray, payloadStart: Int, length: Int): MediaFormat? {
        if (length < 12) return null
        var position = payloadStart + 8 // 跳过 version/flags(4) + entry_count(4)
        val end = payloadStart + length
        while (position + 8 <= end) {
            val size = readUInt32(stsd, position).toInt()
            if (size < 8 || position + size > end) break
            val type = fourCc(stsd, position + 4)
            if (type == "avc1" || type == "avc3") {
                if (position + 16 + 70 + 8 > end) return null
                // 视觉样本条目头：SampleEntry(8) + pre_defined(2) + reserved(2)
                // + pre_defined(12) 后为 width(2)/height(2)，子盒（avcC）从
                // 条目头后 86 字节开始。
                val width = readUInt32(stsd, position + 32) and 0xFFFF
                val height = readUInt32(stsd, position + 34) and 0xFFFF
                var childPos = position + 16 + 70
                val childEnd = position + size
                while (childPos + 8 <= childEnd) {
                    val childSize = readUInt32(stsd, childPos).toInt()
                    if (childSize < 8 || childPos + childSize > childEnd) break
                    if (fourCc(stsd, childPos + 4) == "avcC") {
                        val csd = parseAvcC(stsd, childPos + 8, childSize - 8) ?: return null
                        return MediaFormat().apply {
                            setString(MediaFormat.KEY_MIME, "video/avc")
                            if (width > 0) setInteger(MediaFormat.KEY_WIDTH, width.toInt())
                            if (height > 0) setInteger(MediaFormat.KEY_HEIGHT, height.toInt())
                            setByteBuffer("csd-0", ByteBuffer.wrap(csd))
                        }
                    }
                    childPos += childSize
                }
            }
            position += size
        }
        return null
    }

    /** 解析 avcC：拼接 SPS/PPS 为 4 字节长度前缀的 csd-0。 */
    private fun parseAvcC(avcC: ByteArray, payloadStart: Int, length: Int): ByteArray? {
        if (length < 7) return null
        var position = payloadStart + 5 // configVersion(1) + profile(1) + compat(1) + level(1) + lengthSize(1)
        val numSps = avcC[position].toInt() and 0x1F
        position += 1
        val spsList = mutableListOf<ByteArray>()
        for (index in 0 until numSps) {
            if (position + 2 > payloadStart + length) return null
            val nalLength = (readUInt32(avcC, position) and 0xFFFF).toInt()
            position += 2
            if (nalLength <= 0 || position + nalLength > payloadStart + length) return null
            spsList.add(avcC.copyOfRange(position, position + nalLength))
            position += nalLength
        }
        if (position >= payloadStart + length) return null
        val numPps = avcC[position].toInt()
        position += 1
        val ppsList = mutableListOf<ByteArray>()
        for (index in 0 until numPps) {
            if (position + 2 > payloadStart + length) return null
            val nalLength = (readUInt32(avcC, position) and 0xFFFF).toInt()
            position += 2
            if (nalLength <= 0 || position + nalLength > payloadStart + length) return null
            ppsList.add(avcC.copyOfRange(position, position + nalLength))
            position += nalLength
        }
        if (spsList.isEmpty()) return null
        // csd-0 = 每个 NAL 前加 4 字节大端长度（与 MediaExtractor 输出一致）。
        val total = spsList.sumOf { it.size + 4 } + ppsList.sumOf { it.size + 4 }
        val csd = ByteBuffer.allocate(total)
        for (nal in spsList + ppsList) {
            csd.putInt(nal.size)
            csd.put(nal)
        }
        return csd.array()
    }

    private fun handleExtractThumbnail(
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        val videoUrl = call.argument<String>("videoUrl").orEmpty()
        val outputName = call.argument<String>("outputName").orEmpty()
        if (videoUrl.isBlank()) {
            result.error("invalid_args", "videoUrl is required.", null)
            return
        }
        thumbnailExecutor.execute {
            try {
                val thumbnailDir =
                    File(context.cacheDir, "happy_time_thumbnails").apply { mkdirs() }
                val safeName =
                    outputName.replace(Regex("[^a-zA-Z0-9_-]"), "_").ifBlank { "thumb" }
                val thumbnailFile = File(thumbnailDir, "${safeName}_thumb.jpg")
                if (!thumbnailFile.exists() || thumbnailFile.length() == 0L) {
                    // 云回看素材是 mvhd duration=0、无 mehd 的分片 MP4，
                    // MediaMetadataRetriever 直接取帧会失败（all codecs failed
                    // to extract frame）；先经 maybeNormalizeVideo 重封装为标准
                    // MP4（与拼接链路同一份归一化缓存），再提取真实首帧。
                    val playable = preparePlayableVideo(videoUrl)
                    extractFirstFrame(playable, thumbnailFile)
                }
                if (!thumbnailFile.exists() || thumbnailFile.length() == 0L) {
                    throw IllegalStateException("Failed to generate video thumbnail")
                }
                postSuccess(result, thumbnailFile.absolutePath)
            } catch (error: Throwable) {
                postError(result, error)
            }
        }
    }

    /**
     * 把素材视频归一化为本地可播放文件：本地路径直接复用，网络地址先落到
     * `happy_time_inputs` 输入缓存（与拼接共用，按 URL 路径去签名缓存），
     * 分片 MP4 重封装为标准 MP4；返回可播放的本地文件。
     */
    private fun preparePlayableVideo(videoUrl: String): File {
        val localFile = File(videoUrl)
        if (localFile.exists()) {
            return maybeNormalizeVideo(localFile, localFile.absolutePath, "video")
        }
        val uri = Uri.parse(videoUrl)
        when (uri.scheme) {
            "file" -> {
                val path = uri.path
                if (path == null || File(path).exists().not()) {
                    throw IllegalStateException("Video file does not exist: $videoUrl")
                }
                return maybeNormalizeVideo(File(path), path, "video")
            }
            "content" -> return File(videoUrl)
            else -> {
                val target = cacheFileFor(videoUrl, "video")
                val downloaded =
                    if (target.exists() && target.length() > 0L) {
                        target
                    } else {
                        downloadVideo(videoUrl, target)
                            ?: throw IllegalStateException("Failed to download $videoUrl")
                    }
                return maybeNormalizeVideo(downloaded, downloaded.absolutePath, "video")
            }
        }
    }

    /**
     * 素材预览播放准备：下载（命中输入缓存直接复用）并归一化分片 MP4，
     * 返回本地可播放路径；Flutter 侧用本地文件播放，规避云回看分片 MP4
     * 时长未知导致 ExoPlayer 起播后停住的问题（与拼接链路同根因）。
     */
    private fun handlePrepareVideo(call: MethodCall, result: MethodChannel.Result) {
        val videoUrl = call.argument<String>("videoUrl").orEmpty()
        if (videoUrl.isBlank()) {
            result.error("invalid_args", "videoUrl is required.", null)
            return
        }
        downloadExecutor.execute {
            try {
                val playable = preparePlayableVideo(videoUrl)
                mainHandler.post { result.success(playable.absolutePath) }
            } catch (error: Throwable) {
                mainHandler.post {
                    result.error(
                        "prepare_failed",
                        error.message ?: "Video preparation failed.",
                        error.toString(),
                    )
                }
            }
        }
    }

    private fun downloadVideo(videoUrl: String, target: File): File? {
        // 独立 .part 后缀：缩略图提取与预览准备可能并发下载同一 URL，
        // 共享 .part 会导致相互覆盖；唯一后缀保证两份内容各自完整，
        // 最后改名者胜出，读取方拿到的永远是完整文件。
        val part = File(target.absolutePath + ".part" + System.nanoTime())
        return try {
            val connection = URL(videoUrl).openConnection() as HttpURLConnection
            connection.connectTimeout = 15000
            connection.readTimeout = 30000
            connection.instanceFollowRedirects = true
            connection.setRequestProperty("Accept-Encoding", "identity")
            connection.connect()
            if (connection.responseCode !in 200..299) {
                connection.disconnect()
                part.delete()
                return null
            }
            connection.inputStream.use { input ->
                part.outputStream().use { output -> input.copyTo(output) }
            }
            connection.disconnect()
            if (part.length() == 0L) {
                part.delete()
                null
            } else {
                target.delete()
                // 原子改名失败时回退到 .part 文件本身（内容已完整）。
                if (part.renameTo(target)) target else part
            }
        } catch (error: Exception) {
            part.delete()
            Log.w(TAG, "Download failed for $videoUrl", error)
            null
        }
    }

    private fun extractFirstFrame(videoFile: File, thumbnailFile: File) {
        val retriever = MediaMetadataRetriever()
        try {
            retriever.setDataSource(videoFile.absolutePath)
            val frame =
                retriever.getFrameAtTime(0, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
            if (frame == null) {
                throw IllegalStateException("No video frame available")
            }
            thumbnailFile.outputStream().use { output ->
                frame.compress(Bitmap.CompressFormat.JPEG, 85, output)
            }
            frame.recycle()
        } finally {
            retriever.release()
        }
    }

    private fun postSuccess(result: MethodChannel.Result, path: String) {
        mainHandler.post { result.success(path) }
    }

    private fun postError(result: MethodChannel.Result, error: Throwable) {
        mainHandler.post {
            result.error(
                "thumbnail_failed",
                error.message ?: "Thumbnail extraction failed.",
                error.toString(),
            )
        }
    }

    // ------------------------------------------------------------------
    // 视频模板装饰：把选中的模板（温暖日记 daily / 夏日胶片 film /
    // 纪念相框 album）以「整幅装饰位图」叠加到每个素材帧上。位图除透明
    // 窗口外全部不透明，透明处露出素材画面；叠加层通过 media3
    // OverlayEffect 烧进输出 MP4。几何与配色按制作页选择器的成片缩略
    // 示意（58×76）等比放大；模板未知或绘制失败时回退纯拼接 + BGM。
    // ------------------------------------------------------------------

    /** 单次合成使用的模板装饰：整幅 ARGB 位图 + 画布尺寸。 */
    private class TemplateDecoration(
        val bitmap: Bitmap,
        val width: Int,
        val height: Int,
    )

    /**
     * 绘制模板装饰位图；模板未知、画布过小/过大或绘制异常时返回 null
     * （调用方保持既有纯拼接行为）。
     */
    private fun buildTemplateDecoration(
        templateCode: String,
        width: Int,
        height: Int,
    ): TemplateDecoration? {
        if (width < 320 || height < 320) return null
        if (width.toLong() * height.toLong() > MAX_CANVAS_PIXELS) return null
        val supported =
            templateCode == "daily" || templateCode == "film" || templateCode == "album"
        if (!supported) {
            Log.w(TAG, "Unsupported happy time template '$templateCode'.")
            return null
        }
        var bitmap: Bitmap? = null
        return try {
            val created = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
            bitmap = created
            val canvas = Canvas(created)
            when (templateCode) {
                "film" -> drawFilmTemplate(canvas, width, height)
                "daily" -> drawDailyTemplate(canvas, width, height)
                else -> drawAlbumTemplate(canvas, width, height)
            }
            TemplateDecoration(created, width, height)
        } catch (error: Throwable) {
            Log.w(TAG, "Template decoration failed for '$templateCode'.", error)
            bitmap?.recycle()
            null
        }
    }

    /**
     * 「夏日胶片」装饰：全幅画面 + 上下半透明深棕遮幅 + 左上 FILM / 右下
     * 拍摄年份落款。尺寸按选择器缩略示意等比放大：遮幅高 12/76≈16%，
     * 文字约占遮幅高一半、边距 5/58≈8.6%，字距 1.2/6=0.2em。
     */
    private fun drawFilmTemplate(canvas: Canvas, width: Int, height: Int) {
        val barHeight = (height * 0.16f).toInt()
        val barPaint =
            Paint().apply { color = 0xCC1D1511.toInt() } // #CC1D1511 半透明深棕
        canvas.drawRect(0f, 0f, width.toFloat(), barHeight.toFloat(), barPaint)
        canvas.drawRect(
            0f,
            (height - barHeight).toFloat(),
            width.toFloat(),
            height.toFloat(),
            barPaint,
        )
        val textPaint =
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.WHITE
                textSize = barHeight * 0.5f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                letterSpacing = 0.2f
            }
        val metrics = textPaint.fontMetrics
        // 基线：让文字在遮幅条内垂直居中。
        val baseline = (barHeight - metrics.ascent - metrics.descent) / 2f
        val margin = width * 0.086f
        canvas.drawText("FILM", margin, baseline, textPaint)
        val year = composeYearLabel()
        canvas.drawText(
            year,
            width - margin - textPaint.measureText(year),
            (height - barHeight) + baseline,
            textPaint,
        )
    }

    /**
     * 「温暖日记」装饰：奶油纸底 + 中央圆角「留白」窗口（透明处露出素材）。
     *
     * 2026-11-24 用户口径：**恢复奶油纸底，但不要再画底部日期落款**——底边
     * 留白带保留（即时照片那种厚下边），只是不再有 `yyyy.MM.dd` 那行字。
     * 窗口几何沿用原口径：上边距 10%、下边距 22%、左右边距 16%，圆角约为
     * 窗口短边的 6%。
     */
    private fun drawDailyTemplate(canvas: Canvas, width: Int, height: Int) {
        canvas.drawColor(0xFFF7ECDF.toInt()) // 奶油纸底
        val window =
            RectF(
                width * 0.16f,
                height * 0.10f,
                width * 0.84f,
                height * 0.78f,
            )
        val radius = min(window.width(), window.height()) * 0.06f
        val hole =
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                xfermode = PorterDuffXfermode(PorterDuff.Mode.CLEAR)
            }
        canvas.drawPath(
            Path().apply {
                addRoundRect(window, radius, radius, Path.Direction.CW)
            },
            hole,
        )
    }

    /**
     * 「纪念相框」装饰：相纸底 + 白卡圆角双层相框（米色描边）+ 内嵌圆角
     * 窗口（透明处露出素材）。边距按缩略示意（纸边 5、描边 1.5、内衬 2，
     * 相对 58 宽缩略图）等比放大：纸边 8.6%、描边 2.6%、内衬 3.4%（按短边）。
     */
    private fun drawAlbumTemplate(canvas: Canvas, width: Int, height: Int) {
        canvas.drawColor(0xFFF4EADC.toInt()) // 相纸底
        val s = min(width, height).toFloat()
        val paperMargin = s * 0.086f
        val card =
            RectF(
                paperMargin,
                paperMargin,
                width - paperMargin,
                height - paperMargin,
            )
        val cardRadius = s * 0.034f
        canvas.drawRoundRect(
            card,
            cardRadius,
            cardRadius,
            Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE },
        )
        // 米色描边画在卡片边缘内侧（不与相纸重叠），再开透明窗口露出素材。
        val borderWidth = s * 0.026f
        val borderInset = borderWidth / 2f
        val borderRect = RectF(card)
        borderRect.inset(borderInset, borderInset)
        val borderPath =
            Path().apply {
                addRoundRect(
                    borderRect,
                    maxOf(1f, cardRadius - borderInset),
                    maxOf(1f, cardRadius - borderInset),
                    Path.Direction.CW,
                )
            }
        canvas.drawPath(
            borderPath,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = 0xFFE0C9A8.toInt() // 米色描边
                style = Paint.Style.STROKE
                strokeWidth = borderWidth
            },
        )
        val padding = s * 0.034f
        val hole = RectF(card)
        hole.inset(borderWidth + padding, borderWidth + padding)
        val holeRadius = maxOf(1f, s * 0.01f)
        val holePaint =
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                xfermode = PorterDuffXfermode(PorterDuff.Mode.CLEAR)
            }
        canvas.drawPath(
            Path().apply {
                addRoundRect(hole, holeRadius, holeRadius, Path.Direction.CW)
            },
            holePaint,
        )
    }

    /** 「夏日胶片」右下角年份落款。 */
    private fun composeYearLabel(): String =
        SimpleDateFormat("yyyy", Locale.US).format(Date())

    /**
     * 模板成片单个素材项的效果：先把素材统一缩放到模板画布（素材分辨率与
     * 首段不一致时也能与装饰层对齐），再叠加整幅模板装饰位图。装饰叠加对象
     * 每个素材项单独创建——OverlayEffect 释放时会释放自己创建的 GL 纹理，
     * 跨素材复用同一个 [BitmapOverlay] 会在前一个素材释放后失效。
     */
    private fun createTemplatedItemEffects(
        volume: Float,
        decoration: TemplateDecoration,
    ): Effects {
        val overlay =
            BitmapOverlay.createStaticBitmapOverlay(
                decoration.bitmap,
                StaticOverlaySettings.Builder()
                    // 叠加层锚点与画面锚点重合（同为左下角）、不缩放：装饰
                    // 位图与画布同尺寸时正好整幅覆盖（见 media3
                    // OverlayMatrixProvider 的锚点平移）。
                    .setBackgroundFrameAnchor(-1f, -1f)
                    .setOverlayFrameAnchor(-1f, -1f)
                    .setScale(1f, 1f)
                    .build(),
            )
        val videoEffects: List<Effect> =
            listOf(
                Presentation.createForWidthAndHeight(
                    decoration.width,
                    decoration.height,
                    Presentation.LAYOUT_SCALE_TO_FIT,
                ),
                OverlayEffect(listOf(overlay)),
            )
        return Effects(listOf(createVolumeProcessor(volume)), videoEffects)
    }

    /**
     * 探测本地素材视频的真实分辨率；探测失败或超过 1080p 上限时返回 null
     * （调用方兜底 720p 画布，避免超大装饰位图的内存峰值）。
     */
    private fun probeVideoSize(path: String?): Pair<Int, Int>? {
        if (path == null) return null
        return try {
            val retriever = MediaMetadataRetriever()
            retriever.setDataSource(path)
            val width =
                retriever
                    .extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)
                    ?.toIntOrNull() ?: 0
            val height =
                retriever
                    .extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)
                    ?.toIntOrNull() ?: 0
            retriever.release()
            if (
                width >= 320 &&
                height >= 320 &&
                width.toLong() * height.toLong() <= MAX_CANVAS_PIXELS
            ) {
                width to height
            } else {
                null
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun buildComposition(
        videoUrls: List<String>,
        audioUrls: List<String>,
        videoDurationsMs: List<Long>,
        audioDurationsMs: List<Long>,
        templateDecoration: TemplateDecoration?,
    ): Composition {
        val videoItems =
            videoUrls.mapIndexed { index, url ->
                EditedMediaItem.Builder(
                    mediaItemWithKnownDuration(
                        asMediaUri(url),
                        videoDurationsMs.getOrNull(index) ?: 0L,
                    ),
                )
                    .setEffects(
                        if (templateDecoration == null) {
                            createVolumeEffects(0.2f)
                        } else {
                            createTemplatedItemEffects(0.2f, templateDecoration)
                        },
                    )
                    .build()
            }
        val sequences =
            mutableListOf(EditedMediaItemSequence.withAudioAndVideoFrom(videoItems))
        if (audioUrls.isNotEmpty()) {
            val audioItems =
                audioUrls.mapIndexed { index, url ->
                    EditedMediaItem.Builder(
                        mediaItemWithKnownDuration(
                            asMediaUri(url),
                            audioDurationsMs.getOrNull(index) ?: 0L,
                        ),
                    ).build()
                }
            val audioSequence =
                EditedMediaItemSequence.Builder(setOf<Int>(C.TRACK_TYPE_AUDIO))
                    .addItems(audioItems)
                    .setIsLooping(true)
                    .build()
            sequences.add(audioSequence)
        }
        return Composition.Builder(sequences).build()
    }

    /**
     * 为素材构造 MediaItem；当时长已知时通过裁剪终点显式给出时长。
     *
     * 分片 MP4（moof/mdat 结构且 mvhd duration=0、无 mehd）的源时长对 Media3 是
     * C.TIME_UNSET，Transformer 会因 "Could not retrieve required duration" 直接失败；
     * 设置 [MediaItem.ClippingConfiguration] 的 endPositionMs 后，
     * ClippingMediaSource 报告的 window 时长即为已知值，合成即可正常进行。
     */
    private fun mediaItemWithKnownDuration(uri: Uri, durationMs: Long): MediaItem {
        if (durationMs <= 0L) return MediaItem.fromUri(uri)
        val clipping =
            MediaItem.ClippingConfiguration.Builder()
                .setEndPositionMs(durationMs)
                .build()
        return MediaItem.fromUri(uri).buildUpon().setClippingConfiguration(clipping).build()
    }

    /**
     * 探测本地素材的时长（毫秒）。
     *
     * 优先用 MediaMetadataRetriever（覆盖普通 MP4/MP3）；取不到时长时回退到
     * [parseFragmentedMp4DurationMs] 解析分片 MP4 的样本时长。
     */
    private fun probeDurationMs(source: String): Long {
        val uri = Uri.parse(source)
        if (uri.scheme == "content") {
            return readDurationMsFromUri(uri)
        }
        val file = File(source)
        if (!file.exists()) return 0L
        val retrieverDuration = readDurationMs(file)
        if (retrieverDuration > 0L) return retrieverDuration
        return parseFragmentedMp4DurationMs(file)
    }

    private fun readDurationMsFromUri(uri: Uri): Long {
        return try {
            val retriever = MediaMetadataRetriever()
            try {
                retriever.setDataSource(context, uri)
                retriever
                    .extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                    ?.toLongOrNull()
                    ?: 0L
            } finally {
                retriever.release()
            }
        } catch (_: Exception) {
            0L
        }
    }

    /**
     * 解析分片 MP4 的媒体时长（毫秒）。
     *
     * 遍历顶层 moof 盒子，累加每个 traf/trun 的样本时长（时间单位为轨道 mdhd
     * timescale，缺失时回退 mvhd timescale）；若存在 mehd 则直接采用其声明的
     * 片段总时长。返回 0 表示无法确定。
     */
    private fun parseFragmentedMp4DurationMs(file: File): Long {
        return try {
            RandomAccessFile(file, "r").use { raf ->
                val length = raf.length()
                if (length <= 8L || length > MAX_FRAGMENTED_MP4_PARSE_BYTES) {
                    return 0L
                }
                var movieTimescale = 0L
                var mehdDuration = 0L
                val trackTimescales = mutableMapOf<Long, Long>()
                val trackDurations = mutableMapOf<Long, Long>()
                var position = 0L
                while (position + 8L <= length) {
                    raf.seek(position)
                    val header = ByteArray(16)
                    if (!readFully(raf, header, 8)) break
                    var size = readUInt32(header, 0)
                    var headerSize = 8L
                    if (size == 1L) {
                        if (!readFully(raf, header, 16)) break
                        size = readUInt64(header, 8)
                        headerSize = 16L
                    } else if (size == 0L) {
                        size = length - position
                    }
                    if (size < headerSize || position + size > length) break
                    when (fourCc(header, 4)) {
                        "moov" -> {
                            val moovSize = (size - headerSize).toInt()
                            val moov = ByteArray(moovSize)
                            if (!readFully(raf, moov, moovSize)) break
                            parseMoovMetadata(moov).also { metadata ->
                                movieTimescale = metadata.first
                                mehdDuration = metadata.second
                                trackTimescales.putAll(metadata.third)
                            }
                        }
                        "moof" -> {
                            val moofSize = (size - headerSize).toInt()
                            if (moofSize > MAX_FRAGMENT_BOX_BYTES) break
                            val moof = ByteArray(moofSize)
                            if (!readFully(raf, moof, moofSize)) break
                            parseMoofDurations(moof, trackDurations)
                        }
                    }
                    position += size
                }
                if (mehdDuration > 0L && movieTimescale > 0L) {
                    return mehdDuration * 1000L / movieTimescale
                }
                var maxDurationMs = 0L
                for ((trackId, duration) in trackDurations) {
                    if (duration <= 0L) continue
                    val timescale =
                        trackTimescales[trackId]?.takeIf { it > 0L } ?: movieTimescale
                    if (timescale <= 0L) continue
                    val durationMs = duration * 1000L / timescale
                    if (durationMs > maxDurationMs) maxDurationMs = durationMs
                }
                maxDurationMs
            }
        } catch (_: Exception) {
            0L
        }
    }

    /** 解析 moov：mvhd timescale、mvex/mehd 总时长、各 trak 的轨道 id 与 mdhd timescale。 */
    private fun parseMoovMetadata(
        moov: ByteArray,
    ): Triple<Long, Long, Map<Long, Long>> {
        var movieTimescale = 0L
        var mehdDuration = 0L
        val trackTimescales = mutableMapOf<Long, Long>()
        var position = 0
        while (position + 8 <= moov.size) {
            val size = readUInt32(moov, position).toInt()
            if (size < 8 || position + size > moov.size) break
            when (fourCc(moov, position + 4)) {
                "mvhd" -> movieTimescale = readTimescale(moov, position + 8)
                "mvex" -> mehdDuration = readMehdDuration(moov, position + 8, size - 8)
                "trak" ->
                    parseTrakMetadata(
                        moov,
                        position + 8,
                        size - 8,
                        trackTimescales,
                    )
            }
            position += size
        }
        return Triple(movieTimescale, mehdDuration, trackTimescales)
    }

    /** 解析 trak 的 tkhd track id 与 mdia/mdhd timescale。 */
    private fun parseTrakMetadata(
        trak: ByteArray,
        payloadStart: Int,
        length: Int,
        trackTimescales: MutableMap<Long, Long>,
    ) {
        var trackId = -1L
        var timescale = 0L
        var position = payloadStart
        val end = payloadStart + length
        while (position + 8 <= end) {
            val size = readUInt32(trak, position).toInt()
            if (size < 8 || position + size > end) break
            when (fourCc(trak, position + 4)) {
                "tkhd" -> {
                    val version = trak[position + 8].toInt() and 0xFF
                    trackId =
                        if (version == 1) {
                            readUInt32(trak, position + 20)
                        } else {
                            readUInt32(trak, position + 12)
                        }
                }
                "mdia" -> timescale = readMdiaTimescale(trak, position + 8, size - 8)
            }
            position += size
        }
        if (trackId > 0L && timescale > 0L) {
            trackTimescales[trackId] = timescale
        }
    }

    private fun readMdiaTimescale(mdia: ByteArray, payloadStart: Int, length: Int): Long {
        var position = payloadStart
        val end = payloadStart + length
        while (position + 8 <= end) {
            val size = readUInt32(mdia, position).toInt()
            if (size < 8 || position + size > end) break
            if (fourCc(mdia, position + 4) == "mdhd") {
                return readTimescale(mdia, position + 8)
            }
            position += size
        }
        return 0L
    }

    /** mvhd/mdhd 的 timescale 字段（version 0/1 偏移不同）。 */
    private fun readTimescale(bytes: ByteArray, payloadStart: Int): Long {
        val version = bytes[payloadStart].toInt() and 0xFF
        return if (version == 1) {
            readUInt32(bytes, payloadStart + 20)
        } else {
            readUInt32(bytes, payloadStart + 12)
        }
    }

    private fun readMehdDuration(mvex: ByteArray, payloadStart: Int, length: Int): Long {
        var position = payloadStart
        val end = payloadStart + length
        while (position + 8 <= end) {
            val size = readUInt32(mvex, position).toInt()
            if (size < 8 || position + size > end) break
            if (fourCc(mvex, position + 4) == "mehd") {
                val version = mvex[position + 8].toInt() and 0xFF
                return if (version == 1) {
                    readUInt64(mvex, position + 12)
                } else {
                    readUInt32(mvex, position + 12)
                }
            }
            position += size
        }
        return 0L
    }

    /** 累加 moof 内各 traf/trun 的样本时长，写入 [trackDurations]（按轨道 id）。 */
    private fun parseMoofDurations(
        moof: ByteArray,
        trackDurations: MutableMap<Long, Long>,
    ) {
        var position = 0
        while (position + 8 <= moof.size) {
            val size = readUInt32(moof, position).toInt()
            if (size < 8 || position + size > moof.size) break
            if (fourCc(moof, position + 4) == "traf") {
                parseTrafDurations(moof, position + 8, size - 8, trackDurations)
            }
            position += size
        }
    }

    private fun parseTrafDurations(
        traf: ByteArray,
        payloadStart: Int,
        length: Int,
        trackDurations: MutableMap<Long, Long>,
    ) {
        var trackId = -1L
        var defaultSampleDuration = 0L
        var trunFlags = 0
        var trunSampleCount = 0
        var trunPayloadOffset = 0
        var hasTrun = false
        var position = payloadStart
        val end = payloadStart + length
        while (position + 8 <= end) {
            val size = readUInt32(traf, position).toInt()
            if (size < 8 || position + size > end) break
            when (fourCc(traf, position + 4)) {
                "tfhd" -> {
                    val flags = readUInt32(traf, position + 8).toInt() and 0xFFFFFF
                    trackId = readUInt32(traf, position + 12)
                    var offset = position + 16
                    if (flags and 0x1 != 0) offset += 8 // base_data_offset
                    if (flags and 0x2 != 0) offset += 4 // sample_description_index
                    if (flags and 0x8 != 0) {
                        defaultSampleDuration = readUInt32(traf, offset)
                        offset += 4
                    }
                }
                "trun" -> {
                    val full = readInt32(traf, position + 8)
                    trunFlags = full and 0xFFFFFF
                    trunSampleCount = readUInt32(traf, position + 12).toInt()
                    trunPayloadOffset = position + 16
                    hasTrun = true
                }
            }
            position += size
        }
        if (!hasTrun || trackId < 0L) return
        if (trunSampleCount <= 0 || trunSampleCount > MAX_TRUN_SAMPLES) return
        val hasSampleDuration = trunFlags and 0x100 != 0
        val hasSampleSize = trunFlags and 0x200 != 0
        val hasSampleFlags = trunFlags and 0x400 != 0
        val hasCto = trunFlags and 0x800 != 0
        if (!hasSampleDuration && defaultSampleDuration <= 0L) return
        // 每个样本最多 12 字节（duration/size/flags），防止越界读取异常文件。
        if (trunPayloadOffset + trunSampleCount * 12 > traf.size) return
        var offset = trunPayloadOffset
        if (trunFlags and 0x1 != 0) offset += 4 // data_offset
        if (trunFlags and 0x4 != 0) offset += 4 // first_sample_flags
        var decodeTime = trackDurations[trackId] ?: 0L
        var presentationEnd = decodeTime
        for (i in 0 until trunSampleCount) {
            val duration =
                if (hasSampleDuration) {
                    readUInt32(traf, offset).also { offset += 4 }
                } else {
                    defaultSampleDuration
                }
            if (hasSampleSize) offset += 4
            if (hasSampleFlags) offset += 4
            val compositionOffset =
                if (hasCto) {
                    // 与 Media3 一致：cto 一律按有符号解析。
                    readInt32(traf, offset).toLong().also { offset += 4 }
                } else {
                    0L
                }
            decodeTime += duration
            if (decodeTime + compositionOffset > presentationEnd) {
                presentationEnd = decodeTime + compositionOffset
            }
        }
        trackDurations[trackId] = presentationEnd
    }

    private fun readUInt32(bytes: ByteArray, offset: Int): Long {
        return ((bytes[offset].toLong() and 0xFF) shl 24) or
            ((bytes[offset + 1].toLong() and 0xFF) shl 16) or
            ((bytes[offset + 2].toLong() and 0xFF) shl 8) or
            (bytes[offset + 3].toLong() and 0xFF)
    }

    private fun readUInt64(bytes: ByteArray, offset: Int): Long {
        var value = 0L
        for (i in 0 until 8) {
            value = (value shl 8) or (bytes[offset + i].toLong() and 0xFF)
        }
        return value
    }

    private fun readInt32(bytes: ByteArray, offset: Int): Int {
        return ((bytes[offset].toInt() and 0xFF) shl 24) or
            ((bytes[offset + 1].toInt() and 0xFF) shl 16) or
            ((bytes[offset + 2].toInt() and 0xFF) shl 8) or
            (bytes[offset + 3].toInt() and 0xFF)
    }

    private fun fourCc(bytes: ByteArray, offset: Int): String {
        return String(bytes, offset, 4, Charsets.ISO_8859_1)
    }

    private fun readFully(raf: RandomAccessFile, buffer: ByteArray, length: Int): Boolean {
        var offset = 0
        while (offset < length) {
            val read = raf.read(buffer, offset, length - offset)
            if (read < 0) return false
            offset += read
        }
        return true
    }

    private fun asMediaUri(source: String): Uri {
        val uri = Uri.parse(source)
        if (uri.scheme == null && File(source).exists()) {
            return Uri.fromFile(File(source))
        }
        return uri
    }

    private fun createVolumeEffects(volume: Float): Effects =
        Effects(listOf(createVolumeProcessor(volume)), listOf<Effect>())

    /** 素材原声统一降到指定音量的通道混合处理器（与既有行为一致）。 */
    private fun createVolumeProcessor(volume: Float): AudioProcessor {
        val processor = ChannelMixingAudioProcessor()
        for (channels in 1..8) {
            val coefficients = FloatArray(channels * channels)
            for (index in 0 until channels) {
                coefficients[index * channels + index] = volume
            }
            processor.putChannelMixingMatrix(
                ChannelMixingMatrix(channels, channels, coefficients),
            )
        }
        return processor
    }

    private fun readDurationMs(file: File): Long {
        return try {
            val retriever = MediaMetadataRetriever()
            retriever.setDataSource(file.absolutePath)
            val duration =
                retriever
                    .extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                    ?.toLongOrNull()
                    ?: 0L
            retriever.release()
            duration
        } catch (_: Exception) {
            0L
        }
    }
}
