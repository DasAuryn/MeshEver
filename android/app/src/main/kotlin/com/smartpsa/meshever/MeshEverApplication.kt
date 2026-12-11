package com.smartpsa.meshever

import android.app.Application

class MeshEverApplication : Application() {
    private var runtime: MeshEverRuntime? = null

    fun getOrCreateRuntime(): MeshEverRuntime {
        return runtime ?: MeshEverRuntime(this).also { runtime = it }
    }

    fun currentRuntime(): MeshEverRuntime? = runtime
}
