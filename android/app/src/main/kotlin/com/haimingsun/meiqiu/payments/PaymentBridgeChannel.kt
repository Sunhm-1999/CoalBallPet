package com.haimingsun.meiqiu.payments

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Handler
import android.os.Looper
import com.alipay.sdk.app.PayTask
import com.tencent.mm.opensdk.modelpay.PayReq
import com.tencent.mm.opensdk.openapi.WXAPIFactory
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference
import java.util.concurrent.Executors

class PaymentBridgeChannel(
    context: Context
) : MethodChannel.MethodCallHandler {
    private val applicationContext = context.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())
    private val executor = Executors.newSingleThreadExecutor()
    private var activity: Activity? = null
    private var pendingWechatResult: MethodChannel.Result? = null
    private var pendingWechatOrderId: String? = null
    // 微信支付结果兜底超时任务：sendReq 成功后注册，收到回调或发起新支付时取消，
    // 防止回调异常丢失（如支付期间进程被回收、停留在微信收银台过久）导致 pending
    // 永久悬挂、后续所有微信支付都被 PAYMENT_IN_PROGRESS 挡住。
    private var wechatTimeoutRunnable: Runnable? = null

    init {
        activeHandler = WeakReference(this)
    }

    fun setActivity(activity: Activity?) {
        this.activity = activity
    }

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isAvailable" -> result.success(isAvailable(call))
            "pay" -> pay(call, result)
            else -> result.notImplemented()
        }
    }

    fun dispose() {
        executor.shutdownNow()
        synchronized(lock) {
            cancelWechatTimeoutLocked()
            pendingWechatResult?.success(
                paymentMap(
                    status = "failed",
                    orderId = pendingWechatOrderId,
                    message = "Payment bridge disposed."
                )
            )
            pendingWechatResult = null
            pendingWechatOrderId = null
        }
        if (activeHandler?.get() === this) {
            activeHandler = null
        }
    }

    private fun isAvailable(call: MethodCall): Boolean {
        val args = mapFrom(call.arguments)
        val config = mapFrom(args["config"])
        return when (paymentChannel(args)) {
            PaymentChannel.WECHAT -> isWechatAvailable(config)
            PaymentChannel.ALIPAY -> isAlipayAvailable()
            PaymentChannel.UNKNOWN -> false
        }
    }

    private fun pay(call: MethodCall, result: MethodChannel.Result) {
        val args = mapFrom(call.arguments)
        val request = mapFrom(args["request"]).ifEmpty { args }
        val config = mapFrom(args["config"])
        when (paymentChannel(request)) {
            PaymentChannel.WECHAT -> payWechat(request, config, result)
            PaymentChannel.ALIPAY -> payAlipay(request, result)
            PaymentChannel.UNKNOWN -> result.success(
                paymentMap(
                    status = "unsupported",
                    orderId = stringValue(request, "orderId"),
                    message = "Unsupported payment channel."
                )
            )
        }
    }

    private fun payAlipay(
        request: Map<*, *>,
        result: MethodChannel.Result
    ) {
        val orderId = stringValue(request, "orderId")
        val orderInfo = stringValue(request, "orderInfo")
        if (orderInfo.isBlank()) {
            result.error("INVALID_ARGUMENT", "Alipay orderInfo is required.", null)
            return
        }
        val currentActivity = activity
        if (currentActivity == null) {
            result.error("NO_ACTIVITY", "Current Activity is required for Alipay.", null)
            return
        }
        executor.execute {
            val payResult = PayTask(currentActivity).payV2(orderInfo, true)
            val payload = paymentMap(
                status = alipayStatus(payResult["resultStatus"]),
                orderId = orderId,
                message = alipayMessage(payResult["resultStatus"])
            )
            mainHandler.post { result.success(payload) }
        }
    }

    private fun payWechat(
        request: Map<*, *>,
        config: Map<*, *>,
        result: MethodChannel.Result
    ) {
        val orderId = stringValue(request, "orderId")
        val appId = stringValue(config, "wechatAppId").ifBlank {
            stringValue(request, "appId")
        }
        val partnerId = stringValue(config, "wechatPartnerId").ifBlank {
            stringValue(request, "partnerId")
        }
        val packageValue = stringValue(config, "wechatPackageValue").ifBlank {
            stringValue(request, "packageValue").ifBlank { "Sign=WXPay" }
        }
        val prepayId = stringValue(request, "prepayId")
        val nonceStr = stringValue(request, "nonceStr")
        val timeStamp = stringValue(request, "timestamp")
        val sign = stringValue(request, "sign")
        if (appId.isBlank() || partnerId.isBlank()) {
            result.error("INVALID_ARGUMENT", "WeChat appId and partnerId are required.", null)
            return
        }
        if (prepayId.isBlank() || nonceStr.isBlank() || timeStamp.isBlank() || sign.isBlank()) {
            result.error("INVALID_ARGUMENT", "WeChat payment parameters are incomplete.", null)
            return
        }
        synchronized(lock) {
            // 上一次微信支付的结果可能因回调异常而悬挂（用户上一笔支付没有等到微信
            // 回调就再次发起）。若直接报 PAYMENT_IN_PROGRESS，Dart 侧会误报“支付结果
            // 未知/处理中”且本次支付永远不会拉起；这里先把旧请求按 timeout 结掉
            // （Dart 侧对 timeout 会进入订单状态轮询收敛），再继续发起本次支付。
            if (pendingWechatResult != null) {
                val staleResult = pendingWechatResult
                val staleOrderId = pendingWechatOrderId
                pendingWechatResult = null
                pendingWechatOrderId = null
                cancelWechatTimeoutLocked()
                mainHandler.post {
                    staleResult?.success(
                        paymentMap(
                            status = "timeout",
                            orderId = staleOrderId,
                            message = "Previous WeChat payment timed out."
                        )
                    )
                }
            }
            pendingWechatResult = result
            pendingWechatOrderId = orderId
            cachedWechatAppId = appId
        }
        val api = WXAPIFactory.createWXAPI(applicationContext, appId, true)
        api.registerApp(appId)
        if (!api.isWXAppInstalled) {
            clearPendingWechat()
            result.success(
                paymentMap(
                    status = "unsupported",
                    orderId = orderId,
                    message = "WeChat is not installed."
                )
            )
            return
        }
        val req = PayReq().apply {
            this.appId = appId
            this.partnerId = partnerId
            this.prepayId = prepayId
            this.packageValue = packageValue
            this.nonceStr = nonceStr
            this.timeStamp = timeStamp
            this.sign = sign
            this.extData = orderId
        }
        val started = api.sendReq(req)
        if (!started) {
            clearPendingWechat()
            result.success(
                paymentMap(
                    status = "failed",
                    orderId = orderId,
                    message = "Failed to start WeChat payment."
                )
            )
            return
        }
        // 兜底超时：微信支付从拉起回调通常远短于该窗口；窗口内没有收到回调就按
        // timeout 结清并清空 pending，避免异常悬挂阻塞同一进程后续的微信支付。
        synchronized(lock) {
            if (pendingWechatResult === result) {
                scheduleWechatTimeoutLocked(orderId, result)
            }
        }
    }

    private fun scheduleWechatTimeoutLocked(
        orderId: String,
        result: MethodChannel.Result
    ) {
        cancelWechatTimeoutLocked()
        val runnable = Runnable {
            var targetResult: MethodChannel.Result? = null
            var targetOrderId: String? = null
            synchronized(lock) {
                if (pendingWechatResult === result && pendingWechatOrderId == orderId) {
                    targetResult = pendingWechatResult
                    targetOrderId = pendingWechatOrderId
                    pendingWechatResult = null
                    pendingWechatOrderId = null
                }
            }
            if (targetResult != null) {
                val settledOrderId = targetOrderId
                mainHandler.post {
                    targetResult?.success(
                        paymentMap(
                            status = "timeout",
                            orderId = settledOrderId,
                            message = "WeChat payment timed out."
                        )
                    )
                }
            }
        }
        wechatTimeoutRunnable = runnable
        mainHandler.postDelayed(runnable, WECHAT_RESULT_TIMEOUT_MS)
    }

    private fun cancelWechatTimeoutLocked() {
        val runnable = wechatTimeoutRunnable
        wechatTimeoutRunnable = null
        if (runnable != null) {
            mainHandler.removeCallbacks(runnable)
        }
    }

    private fun handleWechatResult(errorCode: Int) {
        val result: MethodChannel.Result?
        val orderId: String?
        synchronized(lock) {
            result = pendingWechatResult
            orderId = pendingWechatOrderId
            pendingWechatResult = null
            pendingWechatOrderId = null
            cancelWechatTimeoutLocked()
        }
        if (result == null) return
        val status = when (errorCode) {
            0 -> "success"
            -2 -> "cancelled"
            else -> "failed"
        }
        val message = when (errorCode) {
            0 -> "WeChat payment succeeded."
            -2 -> "WeChat payment was cancelled."
            else -> "WeChat payment failed: $errorCode"
        }
        val payload = paymentMap(status = status, orderId = orderId, message = message)
        mainHandler.post { result.success(payload) }
    }

    private fun clearPendingWechat() {
        synchronized(lock) {
            pendingWechatResult = null
            pendingWechatOrderId = null
            cancelWechatTimeoutLocked()
        }
    }

    private fun isWechatAvailable(config: Map<*, *>): Boolean {
        val appId = stringValue(config, "wechatAppId").ifBlank { cachedWechatAppId }
        if (appId.isBlank()) return false
        return try {
            val api = WXAPIFactory.createWXAPI(applicationContext, appId, true)
            api.isWXAppInstalled
        } catch (_: Throwable) {
            false
        }
    }

    private fun isAlipayAvailable(): Boolean {
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse("alipays://platformapi/startapp"))
        val flags = PackageManager.MATCH_DEFAULT_ONLY
        return applicationContext.packageManager.queryIntentActivities(intent, flags).isNotEmpty()
    }

    private fun paymentChannel(map: Map<*, *>): PaymentChannel {
        return when (stringValue(map, "payChannel", "channel").lowercase()) {
            "wechat", "1" -> PaymentChannel.WECHAT
            "alipay", "2" -> PaymentChannel.ALIPAY
            else -> PaymentChannel.UNKNOWN
        }
    }

    private enum class PaymentChannel {
        WECHAT,
        ALIPAY,
        UNKNOWN
    }

    companion object {
        const val CHANNEL = "furball_home/payments"

        // 微信支付回调兜底窗口：超过该时长未收到微信回调按 timeout 结清，
        // 避免异常悬挂导致后续微信支付被 PAYMENT_IN_PROGRESS 阻塞。
        const val WECHAT_RESULT_TIMEOUT_MS = 3 * 60 * 1000L

        private val lock = Any()

        @Volatile
        private var cachedWechatAppId: String = ""

        private var activeHandler: WeakReference<PaymentBridgeChannel>? = null

        fun currentWechatAppId(): String = cachedWechatAppId

        fun dispatchWechatResult(errorCode: Int): Boolean {
            // 返回是否已送达 Flutter：false 表示支付期间 App 进程被杀后冷启动，
            // PaymentBridgeChannel 尚未注册（activeHandler 为空），结果无法直达。
            val handler = activeHandler?.get()
            if (handler == null) return false
            handler.handleWechatResult(errorCode)
            return true
        }
    }
}

private fun paymentMap(
    status: String,
    orderId: String?,
    message: String?
): Map<String, Any?> {
    return mapOf(
        "status" to status,
        "orderId" to orderId,
        "message" to message,
        "extra" to emptyMap<String, Any?>()
    )
}

private fun mapFrom(value: Any?): Map<*, *> {
    return value as? Map<*, *> ?: emptyMap<Any, Any>()
}

private fun stringValue(map: Map<*, *>, vararg keys: String): String {
    for (key in keys) {
        val value = map[key]
        if (value != null) return value.toString()
    }
    return ""
}

private fun alipayStatus(resultStatus: String?): String {
    return when (resultStatus) {
        "9000" -> "success"
        "8000" -> "waitingCheck"
        "6001" -> "cancelled"
        else -> "failed"
    }
}

private fun alipayMessage(resultStatus: String?): String {
    return when (resultStatus) {
        "9000" -> "Alipay payment succeeded."
        "8000" -> "Alipay payment is processing."
        "6001" -> "Alipay payment was cancelled."
        else -> "Alipay payment failed: $resultStatus"
    }
}
