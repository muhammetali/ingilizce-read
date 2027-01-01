package com.fixmob.litline

import android.content.Context
import android.graphics.Typeface
import android.os.Build
import android.text.TextUtils
import android.util.TypedValue
import android.view.Gravity
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import com.google.android.gms.ads.nativead.NativeAd
import com.google.android.gms.ads.nativead.NativeAdView
import io.flutter.plugins.googlemobileads.NativeAdFactory
import kotlin.math.roundToInt

/**
 * Draws an ad in the library: its label, its icon and title, its text, and what it leads to. The network only counts
 * an ad in a view of its own, so Flutter cannot draw it. Colours and measures come from there: see card_look.dart.
 */
class AdCardFactory(private val context: Context) : NativeAdFactory {
    companion object {
        const val NAME = "ad_card"
    }

    override fun createNativeAd(ad: NativeAd, customOptions: MutableMap<String, Any>?): NativeAdView {
        val look = Look(requireNotNull(customOptions) { "An ad needs its look" })
        val label = text(look.text("label"), look, size = "labelSize", color = "pencil")
        val title = text(ad.headline, look, size = "titleSize", color = "ink")
        val body = text(ad.body, look, size = "bodySize", color = "pencil", lines = look.number("bodyLines").toInt())
        val action = text(ad.callToAction, look, size = "actionSize", color = "pen").apply {
            typeface = look.typeface("actionWeight")
            gravity = Gravity.CENTER_VERTICAL
            minHeight = look.pixels("action")
        }
        val icon = ad.icon?.drawable?.let { drawable -> ImageView(context).apply { setImageDrawable(drawable) } }

        val head = LinearLayout(context).apply {
            gravity = Gravity.CENTER_VERTICAL
            minimumHeight = look.pixels("icon")
            icon?.let {
                addView(it, LinearLayout.LayoutParams(look.pixels("icon"), look.pixels("icon")).apply {
                    marginEnd = look.pixels("iconGap")
                })
            }
            addView(title, LinearLayout.LayoutParams(WRAP_CONTENT, WRAP_CONTENT))
        }
        val column = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            val below = { LinearLayout.LayoutParams(WRAP_CONTENT, WRAP_CONTENT).apply { topMargin = look.pixels("gap") } }
            addView(label)
            addView(head, below())
            addView(body, below())
            // Only the words can be touched, not the empty room beside them.
            addView(action, LinearLayout.LayoutParams(WRAP_CONTENT, WRAP_CONTENT))
        }
        return NativeAdView(context).apply {
            setBackgroundColor(look.color("paper"))
            addView(column, MATCH_PARENT, WRAP_CONTENT)
            headlineView = title
            bodyView = body
            callToActionView = action
            iconView = icon
            setNativeAd(ad)
        }
    }

    private fun text(words: String?, look: Look, size: String, color: String, lines: Int = 1) =
        TextView(context).apply {
            text = words
            // Not in "sp": Flutter has already made the letters as large as the reader wants them.
            setTextSize(TypedValue.COMPLEX_UNIT_DIP, look.number(size).toFloat())
            setTextColor(look.color(color))
            includeFontPadding = false
            maxLines = lines
            ellipsize = TextUtils.TruncateAt.END
        }

    private inner class Look(private val options: Map<String, Any>) {
        fun text(name: String) = options.getValue(name) as String

        fun number(name: String) = (options.getValue(name) as Number).toDouble()

        fun color(name: String) = (options.getValue(name) as Number).toInt()

        /** Before Android 9 the letters of the phone are either regular or bold. */
        fun typeface(name: String): Typeface =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                Typeface.create(Typeface.DEFAULT, number(name).toInt(), false)
            } else {
                Typeface.DEFAULT_BOLD
            }

        fun pixels(name: String) = (number(name) * context.resources.displayMetrics.density).roundToInt()
    }
}
