package com.coderoute.app

import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.Image
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import androidx.core.app.NotificationCompat
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class ScreenCaptureService : Service() {
    private var mediaProjection: MediaProjection? = null
    private var virtualDisplay: VirtualDisplay? = null
    private var imageReader: ImageReader? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    private val displayWidth: Int
        get() = applicationContext.resources.displayMetrics.widthPixels
    private val displayHeight: Int
        get() = applicationContext.resources.displayMetrics.heightPixels
    private val displayDensity: Int
        get() = applicationContext.resources.displayMetrics.densityDpi

    override fun onCreate() {
        super.onCreate()
        instance = this
        createNotificationChannel()
        startForeground(NOTIFICATION_ID, buildNotification())
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopSelf()
            return START_NOT_STICKY
        }
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    fun startCapture(): Boolean {
        if (mediaProjection != null) return true

        val projectionData = MediaProjectionHolder.projectionData ?: return false
        val manager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        mediaProjection = manager.getMediaProjection(Activity.RESULT_OK, projectionData)
        return createVirtualDisplay()
    }

    private fun createVirtualDisplay(): Boolean {
        val width = displayWidth
        val height = displayHeight
        val density = displayDensity

        imageReader = ImageReader.newInstance(
            width, height, PixelFormat.RGBA_8888, 2
        )

        virtualDisplay = mediaProjection?.createVirtualDisplay(
            "CodeRouteCapture",
            width, height, density,
            DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
            imageReader?.surface, null, mainHandler
        )

        return virtualDisplay != null
    }

    fun captureOneFrame(result: MethodChannel.Result) {
        val reader = imageReader ?: run {
            result.error("NO_READER", "ImageReader not initialized", null)
            return
        }

        val image = reader.acquireLatestImage()
        if (image == null) {
            result.success(null)
            return
        }

        try {
            val bitmap = imageToBitmap(image)
            val bytes = bitmapToJpegBytes(bitmap)
            bitmap.recycle()
            result.success(bytes)
        } catch (e: Exception) {
            result.error("CAPTURE_ERROR", e.message, null)
        } finally {
            image.close()
        }
    }

    private fun imageToBitmap(image: Image): Bitmap {
        val planes = image.planes
        val buffer = planes[0].buffer
        val pixelStride = planes[0].pixelStride
        val rowStride = planes[0].rowStride
        val width = image.width
        val height = image.height

        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val pixels = IntArray(width * height)

        val rowBytes = ByteArray(rowStride)
        for (y in 0 until height) {
            buffer.position(y * rowStride)
            buffer.get(rowBytes, 0, rowStride)
            for (x in 0 until width) {
                val i = x * pixelStride
                val r = rowBytes[i].toInt() and 0xFF
                val g = rowBytes[i + 1].toInt() and 0xFF
                val b = rowBytes[i + 2].toInt() and 0xFF
                val a = rowBytes[i + 3].toInt() and 0xFF
                pixels[y * width + x] = (a shl 24) or (r shl 16) or (g shl 8) or b
            }
        }

        bitmap.setPixels(pixels, 0, width, 0, 0, width, height)
        return bitmap
    }

    private fun bitmapToJpegBytes(bitmap: Bitmap): ByteArray {
        val stream = ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.JPEG, 85, stream)
        return stream.toByteArray()
    }

    fun stopCapture() {
        virtualDisplay?.release()
        virtualDisplay = null
        imageReader?.close()
        imageReader = null
        mediaProjection?.stop()
        mediaProjection = null
    }

    override fun onDestroy() {
        stopCapture()
        instance = null
        super.onDestroy()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Capture d'écran",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Service de capture d'écran pour l'analyse QCM"
                setShowBadge(false)
            }
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(): Notification {
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Code Route IA")
            .setContentText("Capture d'écran active pour l'analyse")
            .setSmallIcon(android.R.drawable.ic_menu_camera)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOngoing(true)
            .build()
    }

    companion object {
        private const val CHANNEL_ID = "code_route_capture"
        private const val NOTIFICATION_ID = 1002
        private const val ACTION_STOP = "com.coderoute.app.STOP_CAPTURE"

        var instance: ScreenCaptureService? = null
            private set
    }
}
