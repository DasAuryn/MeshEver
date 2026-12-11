package com.smartpsa.meshever

import android.Manifest
import android.app.Activity
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONException
import java.security.MessageDigest

class ChatNotifications(
    context: Context,
    messenger: BinaryMessenger,
    private val activityProvider: () -> Activity?,
) : MethodChannel.MethodCallHandler {
    private val context = context.applicationContext
    private val channel = MethodChannel(messenger, "app.meshever/chat_notifications")
    private val preferences = this.context.getSharedPreferences("meshever.notifications", Context.MODE_PRIVATE)
    private val manager = this.context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    private val notificationManager = NotificationManagerCompat.from(this.context)
    private val recentIds = readRecentIds()
    private val openingIds = readRecentIds(OPENED_KEY).toCollection(linkedSetOf())
    private var initialized = false
    private var resumed = false
    private var requesting = false
    private var dartReady = false
    private var pendingOpen: Map<String, Any>? = null
    private var lastState: Map<String, Boolean>? = null
    private var disposed = false

    init {
        createChannel()
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (disposed) {
            result.error("unavailable", null, null)
            return
        }
        when (call.method) {
            "initialize" -> {
                initialized = true
                if (!preferences.contains(ENABLED_KEY)) {
                    preferences.edit().putBoolean(ENABLED_KEY, true).apply()
                }
                refreshState()
                result.success(state())
                requestAuthorizationIfNeeded()
            }
            "getState" -> {
                refreshState()
                result.success(state())
                requestAuthorizationIfNeeded()
            }
            "setEnabled" -> {
                val enabled = call.arguments as? Boolean
                if (enabled == null) {
                    result.error("invalid_arguments", null, null)
                    return
                }
                preferences.edit().putBoolean(ENABLED_KEY, enabled).apply()
                if (!enabled) clearChatNotifications()
                if (enabled) initialized = true
                refreshState()
                result.success(state())
                if (enabled) requestAuthorizationIfNeeded()
            }
            "show" -> show(call.arguments, result)
            "takePendingOpen" -> {
                dartReady = true
                val target = pendingOpen
                pendingOpen = null
                result.success(target)
            }
            else -> result.notImplemented()
        }
    }

    fun onResume() {
        if (disposed) return
        resumed = true
        if (initialized) {
            createChannel()
            refreshState()
            requestAuthorizationIfNeeded()
        }
    }

    fun onPause() {
        resumed = false
    }

    fun onActivityDetached() {
        onPause()
        if (PermissionRequests.cancel(PERMISSION_REQUEST_CODE)) {
            preferences.edit().putBoolean(AUTHORIZATION_ATTEMPTED_KEY, false).apply()
        }
        requesting = false
    }

    fun onRequestPermissionsResult(requestCode: Int): Boolean {
        if (requestCode != PERMISSION_REQUEST_CODE) return false
        requesting = false
        if (!disposed) refreshState()
        return true
    }

    fun handleIntent(intent: Intent?) {
        if (disposed || intent?.action != OPEN_ACTION) return
        val id = intent.getStringExtra(EXTRA_ID) ?: return
        val protocol = intent.getStringExtra(EXTRA_PROTOCOL) ?: return
        val deviceId = intent.getStringExtra(EXTRA_DEVICE_ID) ?: return
        val channelIndex = intent.getIntExtra(EXTRA_CHANNEL, -1)
        if (!id.startsWith(IDENTIFIER_PREFIX) || !validProtocol(protocol) || deviceId.isBlank() || channelIndex < 0) return
        if (!openingIds.add(id)) return
        while (openingIds.size > 1000) openingIds.remove(openingIds.first())
        preferences.edit().putString(OPENED_KEY, JSONArray(openingIds.toList()).toString()).apply()
        val payload = mutableMapOf<String, Any>(
            "protocol" to protocol,
            "deviceId" to deviceId,
            "channel" to channelIndex,
        )
        intent.getStringExtra(EXTRA_PEER_ID)?.takeIf { it.isNotEmpty() }?.let { payload["peerId"] = it }
        intent.getStringExtra(EXTRA_PEER_NAME)?.let { payload["peerName"] = it }
        intent.removeExtra(EXTRA_ID)
        manager.cancel(id, CHAT_NOTIFICATION_ID)
        if (dartReady) channel.invokeMethod("opened", payload) else pendingOpen = payload
    }

    fun dispose() {
        onActivityDetached()
        disposed = true
        resumed = false
        channel.setMethodCallHandler(null)
        pendingOpen = null
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val notificationChannel = NotificationChannel(
            CHANNEL_ID,
            context.getString(R.string.notification_channel_messages),
            NotificationManager.IMPORTANCE_HIGH,
        )
        notificationChannel.lockscreenVisibility = NotificationCompat.VISIBILITY_PRIVATE
        manager.createNotificationChannel(notificationChannel)
    }

    private fun permission(): Permission {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            return if (!requesting && preferences.getBoolean(AUTHORIZATION_ATTEMPTED_KEY, false)) Permission.DENIED else Permission.UNDETERMINED
        }
        if (!notificationManager.areNotificationsEnabled()) return Permission.DENIED
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            manager.getNotificationChannel(CHANNEL_ID)?.importance == NotificationManager.IMPORTANCE_NONE
        ) return Permission.DENIED
        return Permission.ALLOWED
    }

    private fun state(): Map<String, Boolean> {
        val permission = permission()
        return mapOf(
            "enabled" to (preferences.getBoolean(ENABLED_KEY, true) && permission == Permission.ALLOWED),
            "permissionDenied" to (permission == Permission.DENIED),
        )
    }

    private fun refreshState() {
        val state = state()
        if (state == lastState) return
        lastState = state
        channel.invokeMethod("stateChanged", state)
    }

    private fun requestAuthorizationIfNeeded() {
        if (!initialized || !resumed || requesting || disposed ||
            !preferences.getBoolean(ENABLED_KEY, true) ||
            Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            preferences.getBoolean(AUTHORIZATION_ATTEMPTED_KEY, false)
        ) return
        if (permission() != Permission.UNDETERMINED) {
            preferences.edit().putBoolean(AUTHORIZATION_ATTEMPTED_KEY, true).apply()
            return
        }
        val activity = activityProvider()?.takeUnless { it.isFinishing || it.isDestroyed } ?: return
        preferences.edit().putBoolean(AUTHORIZATION_ATTEMPTED_KEY, true).apply()
        requesting = true
        try {
            PermissionRequests.request(activity, arrayOf(Manifest.permission.POST_NOTIFICATIONS), PERMISSION_REQUEST_CODE)
        } catch (_: RuntimeException) {
            requesting = false
            refreshState()
        }
    }

    private fun show(arguments: Any?, result: MethodChannel.Result) {
        if (!preferences.getBoolean(ENABLED_KEY, true) || permission() != Permission.ALLOWED) {
            refreshState()
            result.success(null)
            return
        }
        val values = arguments as? Map<*, *>
        val messageId = values?.get("id") as? String
        val text = values?.get("text") as? String
        val sender = values?.get("sender") as? String
        val radioName = values?.get("radioName") as? String
        val target = values?.get("target") as? Map<*, *>
        val protocol = target?.get("protocol") as? String
        val deviceId = target?.get("deviceId") as? String
        val channelIndex = target?.get("channel") as? Number
        val peerId = target?.get("peerId")
        val peerName = target?.get("peerName")
        if (messageId.isNullOrEmpty() || text == null || sender == null || radioName == null ||
            protocol == null || !validProtocol(protocol) || deviceId.isNullOrBlank() ||
            channelIndex == null || channelIndex.toLong() !in 0..Int.MAX_VALUE.toLong() ||
            channelIndex.toDouble() != channelIndex.toLong().toDouble() ||
            (peerId != null && (peerId !is String || peerId.isEmpty())) ||
            (peerName != null && peerName !is String)
        ) {
            result.error("invalid_arguments", null, null)
            return
        }
        val digest = MessageDigest.getInstance("SHA-256").digest(messageId.toByteArray(Charsets.UTF_8))
            .joinToString("") { "%02x".format(it.toInt() and 0xff) }
        val identifier = IDENTIFIER_PREFIX + digest
        if (recentIds.contains(identifier)) {
            result.success(null)
            return
        }
        val intent = Intent(context, MainActivity::class.java).apply {
            action = OPEN_ACTION
            data = Uri.Builder().scheme("meshever").authority("notification").appendPath(digest).build()
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(EXTRA_ID, identifier)
            putExtra(EXTRA_PROTOCOL, protocol)
            putExtra(EXTRA_DEVICE_ID, deviceId)
            putExtra(EXTRA_CHANNEL, channelIndex.toInt())
            if (peerId is String) putExtra(EXTRA_PEER_ID, peerId)
            if (peerName is String) putExtra(EXTRA_PEER_NAME, peerName)
        }
        val pendingIntent = PendingIntent.getActivity(
            context,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(context.getString(R.string.notification_new_message))
            .setContentText(text)
            .setSubText("$sender · $radioName")
            .setStyle(NotificationCompat.BigTextStyle().bigText(text).setSummaryText("$sender · $radioName"))
            .setContentIntent(pendingIntent)
            .setAutoCancel(true)
            .setCategory(NotificationCompat.CATEGORY_MESSAGE)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setDefaults(NotificationCompat.DEFAULT_SOUND)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .build()
        try {
            notificationManager.notify(identifier, CHAT_NOTIFICATION_ID, notification)
            recentIds.add(identifier)
            while (recentIds.size > 1000) recentIds.removeAt(0)
            preferences.edit().putString(DELIVERED_KEY, JSONArray(recentIds).toString()).apply()
            result.success(null)
        } catch (_: SecurityException) {
            refreshState()
            result.error("notification_failed", null, null)
        } catch (_: RuntimeException) {
            result.error("notification_failed", null, null)
        }
    }

    private fun clearChatNotifications() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            manager.activeNotifications.filter { it.tag?.startsWith(IDENTIFIER_PREFIX) == true }
                .forEach { manager.cancel(it.tag, it.id) }
        } else {
            recentIds.forEach { manager.cancel(it, CHAT_NOTIFICATION_ID) }
        }
    }

    private fun readRecentIds(key: String = DELIVERED_KEY): MutableList<String> {
        val saved = preferences.getString(key, null) ?: return mutableListOf()
        return try {
            val values = JSONArray(saved)
            (0 until values.length()).mapNotNull { values.optString(it).takeIf(String::isNotEmpty) }
                .takeLast(1000).toMutableList()
        } catch (_: JSONException) {
            mutableListOf()
        }
    }

    private fun validProtocol(protocol: String) = protocol == "meshtastic" || protocol == "meshcore"

    private enum class Permission { UNDETERMINED, DENIED, ALLOWED }

    companion object {
        const val PERMISSION_REQUEST_CODE = 6401
        private const val CHANNEL_ID = "meshever.chat.messages"
        private const val IDENTIFIER_PREFIX = "meshever.chat."
        private const val CHAT_NOTIFICATION_ID = 1
        private const val OPEN_ACTION = "app.meshever.OPEN_CHAT_NOTIFICATION"
        private const val EXTRA_ID = "meshever.notification.id"
        private const val EXTRA_PROTOCOL = "meshever.notification.protocol"
        private const val EXTRA_DEVICE_ID = "meshever.notification.deviceId"
        private const val EXTRA_CHANNEL = "meshever.notification.channel"
        private const val EXTRA_PEER_ID = "meshever.notification.peerId"
        private const val EXTRA_PEER_NAME = "meshever.notification.peerName"
        private const val ENABLED_KEY = "enabled"
        private const val AUTHORIZATION_ATTEMPTED_KEY = "authorizationAttempted.v1"
        private const val DELIVERED_KEY = "recentIDs"
        private const val OPENED_KEY = "openedIDs"
    }
}
