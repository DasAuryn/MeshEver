package com.smartpsa.meshever

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference

class MeshEverRuntime(private val application: MeshEverApplication) {
    val engine = FlutterEngine(application)
    private var activityReference: WeakReference<Activity>? = null
    private var foreground = false
    private var radiosActive = false
    private var serviceRunning = false
    private var serviceStartRequested = false
    private val handler = Handler(Looper.getMainLooper())
    private val messenger = engine.dartExecutor.binaryMessenger
    val notifications = ChatNotifications(application, messenger, ::currentActivity)
    val location = PhoneLocation(application, messenger, ::currentActivity)
    private val permissionsChannel = MethodChannel(messenger, "app.meshever/ble_permissions")
    private val serviceChannel = MethodChannel(messenger, "app.meshever/radio_service")
    private val backgroundChannel = MethodChannel(messenger, "app.meshever/background")
    private val permissionWaiters = mutableListOf<MethodChannel.Result>()
    private var wakeLock: PowerManager.WakeLock? = null
    private var leaseExpiry: Runnable? = null

    init {
        permissionsChannel.setMethodCallHandler { call, result ->
            if (call.method == "ensurePermissions") ensureBlePermissions(result) else result.notImplemented()
        }
        serviceChannel.setMethodCallHandler { call, result ->
            if (call.method != "setActive") {
                result.notImplemented()
            } else {
                val active = call.arguments as? Boolean
                if (active == null) {
                    result.error("invalid_arguments", null, null)
                } else {
                    radiosActive = active
                    result.success(syncRadioService())
                }
            }
        }
        backgroundChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "begin" -> result.success(beginBackgroundLease())
                "end" -> {
                    endBackgroundLease()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        engine.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
    }

    fun attachActivity(activity: Activity) {
        activityReference = WeakReference(activity)
    }

    fun onResume(activity: Activity) {
        attachActivity(activity)
        foreground = true
        PermissionRequests.setForeground(true)
        notifications.onResume()
        syncRadioService()
    }

    fun onPause(activity: Activity) {
        if (activityReference?.get() !== activity) return
        foreground = false
        PermissionRequests.setForeground(false)
        notifications.onPause()
    }

    fun detachActivity(activity: Activity) {
        if (activityReference?.get() !== activity) {
            PermissionRequests.cancel(activity)
            return
        }
        foreground = false
        PermissionRequests.setForeground(false)
        notifications.onActivityDetached()
        location.onActivityDetached()
        PermissionRequests.cancel(activity)
        completePermissionWaiters(false)
        activityReference = null
    }

    fun onRequestPermissionsResult(requestCode: Int) {
        notifications.onRequestPermissionsResult(requestCode)
        location.onRequestPermissionsResult(requestCode)
        if (requestCode == BLE_PERMISSION_REQUEST_CODE) {
            val granted = hasBlePermissions()
            completePermissionWaiters(granted)
            syncRadioService()
        }
        PermissionRequests.completed(requestCode)
    }

    fun canRunRadioService(): Boolean = radiosActive && hasBlePermissions()

    fun onServiceStarted() {
        serviceRunning = true
        serviceStartRequested = false
    }

    fun onServiceStopped() {
        serviceRunning = false
        serviceStartRequested = false
        endBackgroundLease(expired = true)
    }

    private fun currentActivity(): Activity? = activityReference?.get()?.takeUnless { it.isFinishing || it.isDestroyed }

    private fun requiredBlePermissions(): Array<String> =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            arrayOf(Manifest.permission.BLUETOOTH_SCAN, Manifest.permission.BLUETOOTH_CONNECT)
        } else {
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }

    private fun hasBlePermissions(): Boolean = requiredBlePermissions().all {
        ContextCompat.checkSelfPermission(application, it) == PackageManager.PERMISSION_GRANTED
    }

    private fun ensureBlePermissions(result: MethodChannel.Result) {
        if (hasBlePermissions()) {
            syncRadioService()
            result.success(true)
            return
        }
        val activity = currentActivity()
        if (activity == null || !foreground) {
            result.success(false)
            return
        }
        permissionWaiters.add(result)
        if (permissionWaiters.size > 1) return
        try {
            PermissionRequests.request(activity, requiredBlePermissions(), BLE_PERMISSION_REQUEST_CODE)
        } catch (_: RuntimeException) {
            completePermissionWaiters(false)
        }
    }

    private fun completePermissionWaiters(granted: Boolean) {
        val waiters = permissionWaiters.toList()
        permissionWaiters.clear()
        waiters.forEach { it.success(granted) }
    }

    private fun syncRadioService(): Boolean {
        if (!radiosActive || !hasBlePermissions()) {
            serviceStartRequested = false
            application.stopService(Intent(application, RadioConnectionService::class.java))
            endBackgroundLease(expired = true)
            return false
        }
        if (serviceRunning || serviceStartRequested) return true
        if (!foreground || currentActivity() == null) return false
        return try {
            serviceStartRequested = true
            ContextCompat.startForegroundService(application, Intent(application, RadioConnectionService::class.java))
            true
        } catch (_: RuntimeException) {
            serviceStartRequested = false
            false
        }
    }

    private fun beginBackgroundLease(): Boolean {
        if (!serviceRunning || !canRunRadioService()) return false
        if (leaseExpiry != null && wakeLock?.isHeld == true) return true
        endBackgroundLease()
        val manager = application.getSystemService(PowerManager::class.java) ?: return false
        return try {
            val lock = manager.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "${application.packageName}:mesh-transfer")
            lock.setReferenceCounted(false)
            lock.acquire(BACKGROUND_LEASE_MILLIS)
            wakeLock = lock
            leaseExpiry = Runnable { endBackgroundLease(expired = true) }
                .also { handler.postDelayed(it, BACKGROUND_LEASE_MILLIS) }
            true
        } catch (_: RuntimeException) {
            endBackgroundLease()
            false
        }
    }

    private fun endBackgroundLease(expired: Boolean = false) {
        val wasActive = leaseExpiry != null
        leaseExpiry?.let(handler::removeCallbacks)
        leaseExpiry = null
        val previousLock = wakeLock
        wakeLock = null
        try {
            if (previousLock?.isHeld == true) previousLock.release()
        } catch (_: RuntimeException) {
            Unit
        }
        if (expired && wasActive) backgroundChannel.invokeMethod("expired", null)
    }

    companion object {
        const val BLE_PERMISSION_REQUEST_CODE = 6403
        private const val BACKGROUND_LEASE_MILLIS = 90_000L
    }
}
