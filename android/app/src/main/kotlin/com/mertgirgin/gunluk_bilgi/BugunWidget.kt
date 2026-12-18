package com.mertgirgin.gunluk_bilgi

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Ana ekran widget'ı: gün numarası, bugün oynanıp oynanmadığı ve seri. Uygulama yalnızca son
 * oyunu yazar (sonGun, seri, dondurma); bugünün durumu her yenilemede burada hesaplanır, böylece
 * uygulama açılmasa da gece yarısı doğru görünür. Hesap Dart'taki gunNumarasi ve canliSeri ile aynı.
 */
class BugunWidget : HomeWidgetProvider() {

  companion object {
    /** 2026-12-15 (1. gün), 1970-01-01'den beri gün olarak. */
    private const val BASLANGIC_EPOCH_GUNU = 20802L
    private const val TR_FARKI_MS = 3 * 3600 * 1000L
    private const val GUN_MS = 86_400_000L

    /** Türkiye saatine (UTC+3, yaz saati yok) göre bugünün gün numarası. */
    fun gunNumarasi(simdiMs: Long): Int =
      ((simdiMs + TR_FARKI_MS) / GUN_MS - BASLANGIC_EPOCH_GUNU + 1).toInt()

    /** Bugün henüz oynamadan geçerli seri: kaçan günler dondurmayla kapanıyorsa seri yaşar. */
    fun canliSeri(sonGun: Int, seri: Int, dondurma: Int, bugun: Int): Int {
      if (sonGun < 0) return 0
      val kacan = bugun - sonGun - 1
      return if (kacan <= dondurma) seri else 0
    }
  }

  override fun onUpdate(
    context: Context,
    appWidgetManager: AppWidgetManager,
    appWidgetIds: IntArray,
    widgetData: SharedPreferences,
  ) {
    val bugun = gunNumarasi(System.currentTimeMillis())
    val sonGun = widgetData.getInt("sonGun", -1)
    val seri = widgetData.getInt("seri", 0)
    val dondurma = widgetData.getInt("dondurma", 0)
    val canli = canliSeri(sonGun, seri, dondurma, bugun)

    val (ust, alt) = when {
      sonGun == bugun -> "Bugün tamam ✓  🔥 $seri" to "Yeni sorular gece yarısı"
      canli > 0 -> "🔥 $canli günlük seri" to "Bugünün 10 sorusu hazır, bozma!"
      else -> "Bugünün 10 sorusu hazır" to "Her soruya 15 saniye"
    }

    for (id in appWidgetIds) {
      val gorunum = RemoteViews(context.packageName, R.layout.widget_bugun).apply {
        setTextViewText(R.id.widget_baslik, "Günlük Bilgi #$bugun")
        setTextViewText(R.id.widget_ust, ust)
        setTextViewText(R.id.widget_alt, alt)
        setOnClickPendingIntent(
          R.id.widget_kok,
          HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
        )
      }
      appWidgetManager.updateAppWidget(id, gorunum)
    }
  }
}
