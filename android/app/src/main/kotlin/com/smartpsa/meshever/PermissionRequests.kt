package com.smartpsa.meshever

import android.app.Activity
import android.os.Handler
import android.os.Looper
import androidx.core.app.ActivityCompat
import java.lang.ref.WeakReference
import java.util.ArrayDeque

object PermissionRequests {
    private data class Request(val activity: WeakReference<Activity>, val permissions: Array<String>, val code: Int)
    private val waiting = ArrayDeque<Request>()
    private var current: Request? = null
    private var foreground = false
    private val handler = Handler(Looper.getMainLooper())

    fun request(activity: Activity, permissions: Array<String>, requestCode: Int) {
        if (current?.code == requestCode || waiting.any { it.code == requestCode }) return
        waiting.add(Request(WeakReference(activity), permissions, requestCode))
        drain()
    }

    fun setForeground(value: Boolean) {
        foreground = value
        drain()
    }

    fun completed(requestCode: Int) {
        if (current?.code == requestCode) current = null
        handler.post { drain() }
    }

    fun cancel(requestCode: Int): Boolean = waiting.removeAll { it.code == requestCode }

    fun cancel(activity: Activity) {
        waiting.removeAll { it.activity.get() === activity }
        if (current?.activity?.get() === activity) current = null
    }

    private fun drain() {
        if (!foreground || current != null) return
        while (waiting.isNotEmpty()) {
            val request = waiting.removeFirst()
            val activity = request.activity.get() ?: continue
            if (activity.isFinishing || activity.isDestroyed) continue
            current = request
            ActivityCompat.requestPermissions(activity, request.permissions, request.code)
            return
        }
    }
}
