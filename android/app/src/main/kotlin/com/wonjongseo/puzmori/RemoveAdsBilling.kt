package com.wonjongseo.puzmori

import android.app.Activity
import android.content.Context
import android.util.Base64
import com.android.billingclient.api.*
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.security.KeyFactory
import java.security.Signature
import java.security.spec.X509EncodedKeySpec

/** Local verification only. No private key, developer API credential or server.
 * The store remains the source of ownership; cached signed receipts support offline play. */
class RemoveAdsBilling(private val activity: Activity) {
    companion object { const val PRODUCT = "puzmori_remove_ads" }
    private val prefs = activity.getSharedPreferences("puzmori_purchases", Context.MODE_PRIVATE)
    private val license = try {
        activity.packageManager.getApplicationInfo(activity.packageName,
            android.content.pm.PackageManager.GET_META_DATA).metaData?.getString("puzmori.billingKey") ?: ""
    } catch (_: Exception) { "" }
    private var pending: MethodChannel.Result? = null
    private var details: ProductDetails? = null
    private var connecting = false
    private val billing = BillingClient.newBuilder(activity)
        .setListener { result, purchases ->
            if (result.responseCode == BillingClient.BillingResponseCode.OK) {
                reconcile(purchases.orEmpty()) { owned ->
                    finishPurchase(if (owned) "purchased" else "pending")
                }
            } else {
                finishPurchase(if (result.responseCode == BillingClient.BillingResponseCode.USER_CANCELED) "cancelled" else "unavailable")
            }
        }
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
        .build()

    private fun signed(json: String, signature: String): Boolean = try {
        if (license.isBlank()) false else {
            val key = KeyFactory.getInstance("RSA").generatePublic(
                X509EncodedKeySpec(Base64.decode(license, Base64.DEFAULT)))
            val verify = Signature.getInstance("SHA1withRSA")
            verify.initVerify(key)
            verify.update(json.toByteArray(Charsets.UTF_8))
            val data = JSONObject(json)
            val products = data.optJSONArray("productIds")
            val hasProduct = data.optString("productId") == PRODUCT ||
                (products != null && (0 until products.length()).any { products.optString(it) == PRODUCT })
            verify.verify(Base64.decode(signature, Base64.DEFAULT)) &&
                hasProduct && data.optString("packageName") == activity.packageName &&
                data.optInt("purchaseState", -1) == 0
        }
    } catch (_: Exception) { false }

    private fun cached(): Boolean = signed(prefs.getString("receipt", "") ?: "",
        prefs.getString("signature", "") ?: "")
    private fun state(status: String) = mapOf("owned" to cached(),
        "price" to details?.oneTimePurchaseOfferDetails?.formattedPrice,
        "status" to status)
    private fun save(p: Purchase) {
        prefs.edit().putString("receipt", p.originalJson).putString("signature", p.signature).apply()
    }

    private fun reconcile(purchases: List<Purchase>, done: (Boolean) -> Unit) {
        val p = purchases.firstOrNull {
            PRODUCT in it.products && it.purchaseState == Purchase.PurchaseState.PURCHASED &&
                signed(it.originalJson, it.signature)
        }
        if (p == null) { done(false); return }
        if (p.isAcknowledged) { save(p); done(true); return }
        billing.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder()
            .setPurchaseToken(p.purchaseToken).build()) {
            val ok = it.responseCode == BillingClient.BillingResponseCode.OK
            if (ok) save(p)
            done(ok)
        }
    }

    private fun connected(done: (Boolean) -> Unit) {
        if (license.isBlank()) { done(false); return }
        if (billing.isReady) { done(true); return }
        if (connecting) { done(false); return }
        connecting = true
        billing.startConnection(object : BillingClientStateListener {
            override fun onBillingServiceDisconnected() { connecting = false }
            override fun onBillingSetupFinished(result: BillingResult) {
                connecting = false
                done(result.responseCode == BillingClient.BillingResponseCode.OK)
            }
        })
    }

    private fun loadProduct(done: () -> Unit) {
        val product = QueryProductDetailsParams.Product.newBuilder()
            .setProductId(PRODUCT).setProductType(BillingClient.ProductType.INAPP).build()
        billing.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder()
            .setProductList(listOf(product)).build()) { result, response ->
            details = if (result.responseCode == BillingClient.BillingResponseCode.OK)
                response.productDetailsList.firstOrNull { it.productId == PRODUCT } else null
            done()
        }
    }

    fun status(result: MethodChannel.Result) {
        connected { ok ->
            if (!ok) { result.success(state("unavailable")); return@connected }
            billing.queryPurchasesAsync(QueryPurchasesParams.newBuilder()
                .setProductType(BillingClient.ProductType.INAPP).build()) { reply, purchases ->
                if (reply.responseCode != BillingClient.BillingResponseCode.OK) {
                    result.success(state("unavailable"))
                } else {
                    if (purchases.none { PRODUCT in it.products }) prefs.edit().clear().apply()
                    reconcile(purchases) {
                        loadProduct { result.success(state("ready")) }
                    }
                }
            }
        }
    }

    fun purchase(result: MethodChannel.Result) {
        if (pending != null || !billing.isReady || cached()) {
            result.success(state("unavailable")); return
        }
        val p = details ?: run { result.success(state("unavailable")); return }
        val offer = p.oneTimePurchaseOfferDetails ?: run { result.success(state("unavailable")); return }
        val item = BillingFlowParams.ProductDetailsParams.newBuilder()
            .setProductDetails(p).setOfferToken(offer.offerToken).build()
        pending = result
        val reply = billing.launchBillingFlow(activity, BillingFlowParams.newBuilder()
            .setProductDetailsParamsList(listOf(item)).build())
        if (reply.responseCode != BillingClient.BillingResponseCode.OK) finishPurchase("unavailable")
    }

    private fun finishPurchase(status: String) {
        val result = pending
        pending = null
        result?.success(state(status))
    }

    fun close() { finishPurchase("unavailable"); billing.endConnection() }
}
