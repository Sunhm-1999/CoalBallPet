package com.haimingsun.meiqiu.payments

import android.app.Activity
import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.util.Log
import com.tencent.mm.opensdk.constants.ConstantsAPI
import com.tencent.mm.opensdk.modelbase.BaseReq
import com.tencent.mm.opensdk.modelbase.BaseResp
import com.tencent.mm.opensdk.modelpay.PayResp
import com.tencent.mm.opensdk.openapi.IWXAPI
import com.tencent.mm.opensdk.openapi.IWXAPIEventHandler
import com.tencent.mm.opensdk.openapi.WXAPIFactory
import com.haimingsun.meiqiu.MainActivity

/**
 * 微信回调逻辑基类：`wxapi.WXPayEntryActivity` / `wxapi.WXEntryActivity`
 * 继承本类。微信支付完成点击「返回商家」时，微信显式拉起回调 Activity 并
 * 携带支付结果（opensdk 6.x 为 token/checksum 通道），本类统一处理：
 * [IWXAPI.handleIntent] 解析 intent → [onResp] 派发结果 → finish。
 *
 * 诊断日志 tag 为 [TAG]，真机复现「返回商家无反应」时用
 * `adb logcat -s FurballWxPay ActivityTaskManager:I` 即可确认：
 * 1) 有 `onCreate` 日志 = 微信已成功拉起回调（问题在解析/派发/任务栈）；
 * 2) 无任何 `FurballWxPay` 日志 = 微信拉起失败（组件/exported/微信侧问题）。
 */
open class PaymentWechatCallbackActivity : Activity(), IWXAPIEventHandler {
    private var api: IWXAPI? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        Log.i(TAG, "onCreate component=${intent.component} action=${intent.action}")
        api = WXAPIFactory.createWXAPI(this, PaymentBridgeChannel.currentWechatAppId())
        val handled = api?.handleIntent(intent, this) ?: false
        Log.i(
            TAG,
            "onCreate handleIntent=$handled appId=${PaymentBridgeChannel.currentWechatAppId()}",
        )
        if (!handled) {
            // 非微信回调（如被其他应用误拉起）或解析失败：避免透明页悬挂，直接结束。
            // 合法支付回跳时 handleIntent 会同步回调 onResp 并 finish，不会走到这里。
            finish()
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        Log.i(TAG, "onNewIntent component=${intent.component} action=${intent.action}")
        setIntent(intent)
        api?.handleIntent(intent, this)
    }

    override fun onReq(req: BaseReq) = Unit

    override fun onResp(resp: BaseResp) {
        Log.i(TAG, "onResp type=${resp.type} errCode=${resp.errCode}")
        if (resp.type == ConstantsAPI.COMMAND_PAY_BY_WX) {
            val delivered = PaymentBridgeChannel.dispatchWechatResult(resp.errCode)
            if (!delivered) {
                // 冷启动：MethodChannel 桥未注册（见类注释），结果无法直达 Flutter；
                // 支付状态由 Flutter 侧既有订单状态查询/轮询恢复。
                Log.w(TAG, "payment bridge not registered (cold start)")
            }
            bringAppToForeground(
                errorCode = resp.errCode,
                orderId = (resp as? PayResp)?.extData,
            )
            finish()
        }
    }

    /**
     * 把 App 带回前台。真机日志（华为等机型）证实：微信以 NEW_TASK 拉起回调时，
     * 即使声明了 singleTask + 空 taskAffinity，部分系统也不会把回调并入 App 主
     * 任务，回调 finish 后前台仍停留在微信（支付结果其实已送达 Flutter）。
     * 这里显式把「根 Activity 为 MainActivity」的 App 主任务移到前台；找不到主
     * 任务（冷启动/异常）时兜底启动 MainActivity，并把结果放进启动 intent。
     */
    private fun bringAppToForeground(errorCode: Int, orderId: String?) {
        var moved = false
        try {
            val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            val mainTask = am.appTasks.firstOrNull { task ->
                task.taskInfo.baseActivity?.className == MainActivity::class.java.name
            }
            if (mainTask != null) {
                mainTask.moveToFront()
                moved = true
            }
        } catch (_: Exception) {
            // 部分 ROM 可能拒绝 appTasks/moveToFront，走下方兜底
        }
        if (!moved) {
            try {
                startActivity(
                    Intent(this, MainActivity::class.java).apply {
                        putExtra(EXTRA_PAY_RESULT_CODE, errorCode)
                        if (orderId != null) putExtra(EXTRA_PAY_ORDER_ID, orderId)
                    },
                )
            } catch (_: Exception) {
                Log.w(TAG, "bringAppToForeground fallback failed")
            }
        }
    }

    companion object {
        private const val TAG = "FurballWxPay"

        /** 冷启动兜底：启动 intent 携带的支付结果码（微信 errCode，0=成功）。 */
        const val EXTRA_PAY_RESULT_CODE = "furball_pay_result_code"

        /** 冷启动兜底：启动 intent 携带的订单号（PayResp.extData）。 */
        const val EXTRA_PAY_ORDER_ID = "furball_pay_order_id"
    }
}
