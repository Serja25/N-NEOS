package com.example.test_fresh_project

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger,"neos/updates").setMethodCallHandler { call,result ->
            if (call.method == "install") NeosUpdates.install(this, call.arguments as String, result)
            else result.notImplemented()
        }
        MethodChannel(engine.dartExecutor.binaryMessenger,"neos/awg").setMethodCallHandler { call,result ->
            when(call.method) {
                "up" -> NeosVpnService.start(applicationContext, call.arguments as Map<*, *>, result)
                "down" -> { NeosVpnService.stop(); result.success(true) }
                "canExclude" -> result.success(android.os.Build.VERSION.SDK_INT >= 33)
                "state" -> result.success(NeosVpnService.state)
                else -> result.notImplemented()
            }
        }
    }
}
