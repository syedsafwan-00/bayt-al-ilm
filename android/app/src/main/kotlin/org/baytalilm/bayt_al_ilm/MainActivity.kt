package org.baytalilm.bayt_al_ilm

import android.Manifest
import android.annotation.SuppressLint
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "org.baytalilm/native"
    private var pendingLocResult: MethodChannel.Result? = null
    private val reqLocationCode = 4011
    private val reqNotifCode = 4012

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "getCurrentLocation" -> handleGetLocation(result)
                "schedulePrayerAlarms" -> {
                    val items = call.argument<List<Map<String, Any>>>("items") ?: emptyList()
                    val location = call.argument<String>("location") ?: ""
                    handleScheduleAlarms(items, location, result)
                }
                "cancelPrayerAlarms" -> {
                    cancelAlarms()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun hasLocationPermission(): Boolean {
        val fine = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
        val coarse = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED
        return fine || coarse
    }

    private fun handleGetLocation(result: MethodChannel.Result) {
        if (!hasLocationPermission()) {
            pendingLocResult = result
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION),
                reqLocationCode
            )
            return
        }
        deliverLastBestLocation(result)
    }

    @SuppressLint("MissingPermission")
    private fun deliverLastBestLocation(result: MethodChannel.Result) {
        try {
            val lm = getSystemService(Context.LOCATION_SERVICE) as LocationManager
            val providers = listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER, LocationManager.PASSIVE_PROVIDER)
            var best: Location? = null
            for (p in providers) {
                if (lm.isProviderEnabled(p)) {
                    val loc = lm.getLastKnownLocation(p) ?: continue
                    if (best == null || loc.accuracy < best.accuracy) {
                        best = loc
                    }
                }
            }
            if (best != null) {
                result.success(mapOf(
                    "lat" to best.latitude,
                    "lng" to best.longitude,
                    "accuracy" to best.accuracy.toDouble()
                ))
            } else {
                result.error("NO_FIX", "No recent GPS/network location fix. Open Maps briefly or select your locality manually.", null)
            }
        } catch (e: Exception) {
            result.error("LOC_ERR", e.message, null)
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == reqLocationCode) {
            val pending = pendingLocResult
            pendingLocResult = null
            if (pending != null) {
                if (hasLocationPermission()) {
                    deliverLastBestLocation(pending)
                } else {
                    pending.error("DENIED", "Location permission denied. You can select your city/locality manually.", null)
                }
            }
        }
    }

    private fun handleScheduleAlarms(items: List<Map<String, Any>>, location: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.POST_NOTIFICATIONS), reqNotifCode)
            }
        }
        cancelAlarms()
        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        var scheduled = 0
        for (item in items) {
            val name = item["name"]?.toString() ?: continue
            val timeLabel = item["timeLabel"]?.toString() ?: ""
            val triggerMs = (item["triggerMs"] as? Number)?.toLong() ?: continue
            val id = (item["id"] as? Number)?.toInt() ?: (2000 + scheduled)
            if (triggerMs <= System.currentTimeMillis()) continue
            val intent = Intent(this, PrayerAlarmReceiver::class.java).apply {
                putExtra("prayer_name", name)
                putExtra("prayer_time", timeLabel)
                putExtra("location", location)
                putExtra("notif_id", id)
            }
            val pi = PendingIntent.getBroadcast(
                this,
                id,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerMs, pi)
            scheduled++
        }
        result.success(scheduled)
    }

    private fun cancelAlarms() {
        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (id in 2000..2012) {
            val intent = Intent(this, PrayerAlarmReceiver::class.java)
            val pi = PendingIntent.getBroadcast(
                this,
                id,
                intent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
            )
            if (pi != null) am.cancel(pi)
        }
    }
}
