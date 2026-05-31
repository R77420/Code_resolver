package com.coderoute.app

import android.app.Activity
import android.content.Intent
import android.media.projection.MediaProjectionManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.coderoute.app/capture"
    private val REQUEST_MEDIA_PROJECTION = 1001

    private lateinit var projectionManager: MediaProjectionManager
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        projectionManager = getSystemService(MEDIA_PROJECTION_SERVICE) as MediaProjectionManager

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestPermission" -> {
                    pendingResult = result
                    requestMediaProjectionPermission()
                }
                "startForegroundService" -> {
                    startCaptureService()
                    result.success(true)
                }
                "startCapture" -> {
                    val started = ScreenCaptureService.instance?.startCapture() ?: false
                    result.success(started)
                }
                "captureCurrentFrame" -> {
                    captureOneFrame(result)
                }
                "stopCapture" -> {
                    ScreenCaptureService.instance?.stopCapture()
                    result.success(true)
                }
                "stopForegroundService" -> {
                    stopCaptureService()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun requestMediaProjectionPermission() {
        val intent = projectionManager.createScreenCaptureIntent()
        startActivityForResult(intent, REQUEST_MEDIA_PROJECTION)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQUEST_MEDIA_PROJECTION) {
            when (resultCode) {
                Activity.RESULT_OK -> {
                    MediaProjectionHolder.projectionData = data
                    pendingResult?.success(true)
                }
                Activity.RESULT_CANCELED -> {
                    pendingResult?.success(false)
                }
            }
            pendingResult = null
        }
    }

    private fun startCaptureService() {
        val intent = Intent(this, ScreenCaptureService::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(intent)
        } else {
            startService(intent)
        }
    }

    private fun stopCaptureService() {
        val intent = Intent(this, ScreenCaptureService::class.java)
        stopService(intent)
    }

    private fun captureOneFrame(result: MethodChannel.Result) {
        val service = ScreenCaptureService.instance ?: run {
            result.error("NO_SERVICE", "Capture service not running", null)
            return
        }
        service.captureOneFrame(result)
    }
}

object MediaProjectionHolder {
    var projectionData: Intent? = null
}
