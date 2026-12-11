package com.smartpsa.meshever

import android.content.Context
import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private lateinit var runtime: MeshEverRuntime

    override fun provideFlutterEngine(context: Context): FlutterEngine {
        runtime = (application as MeshEverApplication).getOrCreateRuntime()
        runtime.attachActivity(this)
        return runtime.engine
    }

    override fun shouldDestroyEngineWithHost() = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        runtime.notifications.handleIntent(intent)
    }

    override fun onResume() {
        super.onResume()
        runtime.onResume(this)
    }

    override fun onPause() {
        runtime.onPause(this)
        super.onPause()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        runtime.notifications.handleIntent(intent)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        runtime.onRequestPermissionsResult(requestCode)
    }

    override fun onDestroy() {
        runtime.detachActivity(this)
        super.onDestroy()
    }
}
