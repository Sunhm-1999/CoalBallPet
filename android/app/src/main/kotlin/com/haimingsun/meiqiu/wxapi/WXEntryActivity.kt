package com.haimingsun.meiqiu.wxapi

import com.haimingsun.meiqiu.payments.PaymentWechatCallbackActivity

/**
 * 微信登录/分享等回调入口（`wxapi` 包固定类名，与 WXPayEntryActivity 同一机制）。
 * 处理逻辑复用 [PaymentWechatCallbackActivity]。
 */
class WXEntryActivity : PaymentWechatCallbackActivity()
