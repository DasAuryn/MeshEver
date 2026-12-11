package com.smartpsa.meshever

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.os.Build
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import androidx.core.content.ContextCompat
import androidx.core.location.LocationManagerCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.math.round

class PhoneLocation(
    context: Context,
    messenger: BinaryMessenger,
    private val activityProvider: () -> Activity?,
) : MethodChannel.MethodCallHandler {
    private val context = context.applicationContext
    private val channel = MethodChannel(messenger, "app.meshever/phone_location")
    private val manager = this.context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
    private val handler = Handler(Looper.getMainLooper())
    private val executor = ContextCompat.getMainExecutor(this.context)
    private var pending: MethodChannel.Result? = null
    private var cancellation: CancellationSignal? = null
    private var timeout: Runnable? = null
    private var approximate = true
    private var permissionRequested = false
    private var permissionRequestInFlight = false
    private var requestId = 0
    private var disposed = false

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (disposed) {
            result.error("unavailable", null, null)
            return
        }
        if (call.method == "cancel") {
            cancel()
            result.success(null)
            return
        }
        if (call.method != "current") {
            result.notImplemented()
            return
        }
        if (pending != null || permissionRequestInFlight) {
            result.error("busy", null, null)
            return
        }
        val arguments = call.arguments as? Map<*, *>
        val requestedApproximate = arguments?.get("approximate") as? Boolean
        if (requestedApproximate == null) {
            result.error("invalid_arguments", null, null)
            return
        }
        val activity = activityProvider()?.takeUnless { it.isFinishing || it.isDestroyed }
        if (manager == null || activity == null) {
            result.error("unavailable", null, null)
            return
        }
        if (!LocationManagerCompat.isLocationEnabled(manager)) {
            result.error("location_disabled", null, null)
            return
        }
        pending = result
        approximate = requestedApproximate
        permissionRequested = false
        val currentRequest = ++requestId
        timeout = Runnable {
            if (currentRequest == requestId && pending != null) fail("timeout")
        }.also { handler.postDelayed(it, TIMEOUT_MILLIS) }
        authorize()
    }

    fun onRequestPermissionsResult(requestCode: Int): Boolean {
        if (requestCode != PERMISSION_REQUEST_CODE) return false
        permissionRequestInFlight = false
        if (!disposed && pending != null) authorize()
        return true
    }

    fun cancel() {
        if (pending != null) fail("cancelled")
    }

    fun onActivityDetached() {
        cancel()
        PermissionRequests.cancel(PERMISSION_REQUEST_CODE)
        permissionRequestInFlight = false
    }

    fun dispose() {
        if (disposed) return
        disposed = true
        cancel()
        channel.setMethodCallHandler(null)
    }

    private fun hasPermission(permission: String) =
        ContextCompat.checkSelfPermission(context, permission) == PackageManager.PERMISSION_GRANTED

    private fun authorize() {
        if (pending == null) return
        val fine = hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)
        val coarse = fine || hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
        if (coarse && (approximate || fine || permissionRequested)) {
            requestLocation()
            return
        }
        if (permissionRequested) {
            fail("denied")
            return
        }
        val activity = activityProvider()?.takeUnless { it.isFinishing || it.isDestroyed }
        if (activity == null) {
            fail("unavailable")
            return
        }
        permissionRequested = true
        permissionRequestInFlight = true
        val permissions = if (approximate) arrayOf(Manifest.permission.ACCESS_COARSE_LOCATION)
        else arrayOf(Manifest.permission.ACCESS_COARSE_LOCATION, Manifest.permission.ACCESS_FINE_LOCATION)
        try {
            PermissionRequests.request(activity, permissions, PERMISSION_REQUEST_CODE)
        } catch (_: RuntimeException) {
            permissionRequestInFlight = false
            fail("unavailable")
        }
    }

    private fun requestLocation() {
        val manager = manager ?: return fail("unavailable")
        if (!LocationManagerCompat.isLocationEnabled(manager)) return fail("location_disabled")
        val coarse = approximate || !hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)
        val preferred = if (coarse) listOf("fused", LocationManager.NETWORK_PROVIDER, LocationManager.GPS_PROVIDER)
        else listOf("fused", LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)
        val providers = preferred.filter { provider ->
            try {
                LocationManagerCompat.hasProvider(manager, provider) && manager.isProviderEnabled(provider)
            } catch (_: RuntimeException) {
                false
            }
        }
        if (providers.isEmpty()) return fail("unavailable")
        requestProvider(providers, 0, requestId)
    }

    private fun requestProvider(providers: List<String>, index: Int, currentRequest: Int) {
        if (pending == null || requestId != currentRequest) return
        val manager = manager ?: return fail("unavailable")
        if (index >= providers.size) return fail("unavailable")
        val signal = CancellationSignal()
        cancellation = signal
        try {
            LocationManagerCompat.getCurrentLocation(manager, providers[index], signal, executor) { location ->
                if (pending == null || requestId != currentRequest || cancellation !== signal) return@getCurrentLocation
                if (!hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION) && !hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)) {
                    fail("denied")
                    return@getCurrentLocation
                }
                if (location == null || !validLocation(location)) {
                    requestProvider(providers, index + 1, currentRequest)
                } else {
                    finish(locationPayload(location))
                }
            }
        } catch (_: SecurityException) {
            if (!hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION) && !hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)) {
                fail("denied")
            } else {
                requestProvider(providers, index + 1, currentRequest)
            }
        } catch (_: RuntimeException) {
            requestProvider(providers, index + 1, currentRequest)
        }
    }

    private fun validLocation(location: Location): Boolean {
        val coarse = approximate || !hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)
        val maximumAge = if (coarse) 3_600_000L else 60_000L
        val age = (SystemClock.elapsedRealtimeNanos() - location.elapsedRealtimeNanos) / 1_000_000L
        return location.latitude.isFinite() && location.longitude.isFinite() &&
            location.latitude in -90.0..90.0 && location.longitude in -180.0..180.0 &&
            location.hasAccuracy() && location.accuracy.isFinite() && location.accuracy >= 0 &&
            age in -5_000L..maximumAge
    }

    private fun locationPayload(location: Location): Map<String, Any> {
        val coarse = approximate || !hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)
        fun grid(value: Double) = round(value * 50.0) / 50.0
        val payload = mutableMapOf<String, Any>(
            "latitude" to if (coarse) grid(location.latitude) else location.latitude,
            "longitude" to if (coarse) grid(location.longitude) else location.longitude,
            "approximate" to coarse,
        )
        val usableVerticalAccuracy = Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
            (location.hasVerticalAccuracy() && location.verticalAccuracyMeters.isFinite() && location.verticalAccuracyMeters > 0)
        if (!coarse && usableVerticalAccuracy && location.hasAltitude() && location.altitude.isFinite() &&
            location.altitude in Int.MIN_VALUE.toDouble()..Int.MAX_VALUE.toDouble()
        ) payload["altitudeMeters"] = location.altitude
        return payload
    }

    private fun fail(code: String) {
        finish(null, code)
    }

    private fun finish(value: Any?, error: String? = null) {
        val result = pending
        pending = null
        if (permissionRequestInFlight && PermissionRequests.cancel(PERMISSION_REQUEST_CODE)) {
            permissionRequestInFlight = false
        }
        ++requestId
        timeout?.let(handler::removeCallbacks)
        timeout = null
        val previousSignal = cancellation
        cancellation = null
        previousSignal?.cancel()
        permissionRequested = false
        if (error == null) result?.success(value) else result?.error(error, null, null)
    }

    companion object {
        const val PERMISSION_REQUEST_CODE = 6402
        private const val TIMEOUT_MILLIS = 40_000L
    }
}
