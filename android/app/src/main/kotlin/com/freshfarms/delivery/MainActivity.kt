package com.freshfarms.delivery

import android.Manifest
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.MediaStore
import android.util.Base64
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL_NAME = "com.freshfarms.delivery/push_notifications"
        private const val NOTIFICATION_CHANNEL_ID = "freshies_delivery_orders_v1"
        private const val NOTIFICATION_CHANNEL_NAME = "Freshies Delivery Orders"
        private const val REQ_POST_NOTIFICATIONS = 1001
        private const val REQ_PICK_GALLERY = 2001
        private const val REQ_PICK_CAMERA = 2002
        private const val REQ_CAMERA_PERMISSION = 2003
    }

    private var methodChannel: MethodChannel? = null
    private var pendingPayload: Map<String, String>? = null
    private var pendingImageResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createNotificationChannel()
        extractPayloadFromIntent(intent)?.let {
            pendingPayload = it
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        methodChannel = channel

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "requestPermission" -> {
                    requestNotificationPermissionIfNeeded()
                    result.success(true)
                }
                "getInitialPayload" -> {
                    val payload = pendingPayload
                    pendingPayload = null
                    result.success(payload)
                }
                "showOrderNotification" -> {
                    val id = call.argument<String>("id") ?: "order"
                    val title = call.argument<String>("title") ?: "New Delivery Order"
                    val body = call.argument<String>("body") ?: ""
                    val assignmentId = call.argument<String>("assignmentId") ?: ""
                    val orderId = call.argument<String>("orderId") ?: ""
                    showSystemNotification(
                        id = id,
                        title = title,
                        body = body,
                        assignmentId = assignmentId,
                        orderId = orderId
                    )
                    result.success(true)
                }
                "cancelNotification" -> {
                    val id = call.argument<String>("id")
                    val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    if (id != null && id.isNotEmpty()) {
                        nm.cancel(id.hashCode())
                    } else {
                        nm.cancelAll()
                    }
                    result.success(true)
                }
                "pickImage" -> {
                    val source = call.argument<String>("source") ?: "gallery"
                    pendingImageResult = result
                    try {
                        if (source == "camera") {
                            val granted = ContextCompat.checkSelfPermission(
                                this,
                                Manifest.permission.CAMERA
                            ) == PackageManager.PERMISSION_GRANTED
                            if (!granted) {
                                ActivityCompat.requestPermissions(
                                    this,
                                    arrayOf(Manifest.permission.CAMERA),
                                    REQ_CAMERA_PERMISSION
                                )
                            } else {
                                launchCameraIntent()
                            }
                        } else {
                            launchGalleryIntent()
                        }
                    } catch (e: Exception) {
                        pendingImageResult = null
                        result.error("PICK_ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun launchCameraIntent() {
        try {
            val takePictureIntent = Intent(MediaStore.ACTION_IMAGE_CAPTURE)
            startActivityForResult(takePictureIntent, REQ_PICK_CAMERA)
        } catch (e: Exception) {
            val res = pendingImageResult
            pendingImageResult = null
            res?.error("CAMERA_ERROR", e.message, null)
        }
    }

    private fun launchGalleryIntent() {
        try {
            val pickIntent = Intent(Intent.ACTION_PICK, MediaStore.Images.Media.EXTERNAL_CONTENT_URI).apply {
                type = "image/*"
            }
            startActivityForResult(pickIntent, REQ_PICK_GALLERY)
        } catch (_: Exception) {
            try {
                val getContentIntent = Intent(Intent.ACTION_GET_CONTENT).apply {
                    type = "image/*"
                    addCategory(Intent.CATEGORY_OPENABLE)
                }
                startActivityForResult(
                    Intent.createChooser(getContentIntent, "Select Photo"),
                    REQ_PICK_GALLERY
                )
            } catch (e: Exception) {
                val res = pendingImageResult
                pendingImageResult = null
                res?.error("GALLERY_ERROR", e.message, null)
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_CAMERA_PERMISSION) {
            if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                launchCameraIntent()
            } else {
                val res = pendingImageResult
                pendingImageResult = null
                res?.success(null)
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_PICK_GALLERY || requestCode == REQ_PICK_CAMERA) {
            val res = pendingImageResult
            pendingImageResult = null
            if (res == null) return

            if (resultCode != Activity.RESULT_OK || data == null) {
                res.success(null)
                return
            }

            try {
                val bitmap: Bitmap? = if (requestCode == REQ_PICK_CAMERA) {
                    @Suppress("DEPRECATION")
                    (data.extras?.get("data") as? Bitmap) ?: data.data?.let { uri ->
                        contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it) }
                    }
                } else {
                    val uri: Uri? = data.data
                    if (uri != null) {
                        contentResolver.openInputStream(uri)?.use { stream ->
                            BitmapFactory.decodeStream(stream)
                        }
                    } else null
                }

                if (bitmap == null) {
                    res.success(null)
                    return
                }

                val scaled = scaleBitmap(bitmap, 640)
                val out = ByteArrayOutputStream()
                scaled.compress(Bitmap.CompressFormat.JPEG, 82, out)
                val base64 = Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP)
                res.success(
                    mapOf(
                        "base64Data" to "data:image/jpeg;base64,$base64",
                        "fileName" to "driver-photo-${System.currentTimeMillis()}.jpg"
                    )
                )
            } catch (e: Exception) {
                res.error("ENCODE_ERROR", e.message, null)
            }
        }
    }

    private fun scaleBitmap(src: Bitmap, maxDim: Int): Bitmap {
        val w = src.width
        val h = src.height
        if (w <= maxDim && h <= maxDim) return src
        val ratio = w.toFloat() / h.toFloat()
        val (nw, nh) = if (ratio > 1f) {
            maxDim to (maxDim / ratio).toInt().coerceAtLeast(1)
        } else {
            (maxDim * ratio).toInt().coerceAtLeast(1) to maxDim
        }
        return Bitmap.createScaledBitmap(src, nw, nh, true)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        extractPayloadFromIntent(intent)?.let { payload ->
            if (methodChannel != null) {
                methodChannel?.invokeMethod("onNotificationTapped", payload)
            } else {
                pendingPayload = payload
            }
        }
    }

    private fun extractPayloadFromIntent(intent: Intent?): Map<String, String>? {
        if (intent == null) return null
        val assignmentId = intent.getStringExtra("assignmentId") ?: ""
        val orderId = intent.getStringExtra("orderId") ?: ""
        if (assignmentId.isEmpty() && orderId.isEmpty()) return null
        intent.removeExtra("assignmentId")
        intent.removeExtra("orderId")
        return mapOf(
            "assignmentId" to assignmentId,
            "orderId" to orderId
        )
    }

    private fun requestNotificationPermissionIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
            if (!granted) {
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    REQ_POST_NOTIFICATIONS
                )
            }
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                NOTIFICATION_CHANNEL_ID,
                NOTIFICATION_CHANNEL_NAME,
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Real-time delivery order assignment notifications"
                enableVibration(true)
                setSound(null, null)
            }
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.createNotificationChannel(channel)
        }
    }

    private fun showSystemNotification(
        id: String,
        title: String,
        body: String,
        assignmentId: String,
        orderId: String
    ) {
        val tapIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("assignmentId", assignmentId)
            putExtra("orderId", orderId)
        }

        val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }

        val pendingIntent = PendingIntent.getActivity(
            this,
            id.hashCode(),
            tapIntent,
            pendingFlags
        )

        val largeIcon = BitmapFactory.decodeResource(resources, R.mipmap.ic_launcher)

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, NOTIFICATION_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
                .setPriority(Notification.PRIORITY_HIGH)
        }

        builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setLargeIcon(largeIcon)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            builder.setColor(0xFF0C831F.toInt())
            builder.setCategory(Notification.CATEGORY_CALL)
            builder.setVisibility(Notification.VISIBILITY_PUBLIC)
        }

        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(id.hashCode(), builder.build())
    }
}
