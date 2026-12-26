package com.haimingsun.meiqiu.wxapi

import com.haimingsun.meiqiu.payments.PaymentWechatCallbackActivity

/**
 * 微信支付回调入口（微信开放平台 Android 接入硬性要求）：
 * 必须位于应用包名下的 `wxapi` 包，且类名固定为 `WXPayEntryActivity`。
 * 微信支付完成点击「返回商家」时，微信按该组件名显式拉起本 Activity 并携带
 * 支付结果（token/checksum 通道），处理逻辑复用 [PaymentWechatCallbackActivity]。
 */
class WXPayEntryActivity : PaymentWechatCallbackActivity()
