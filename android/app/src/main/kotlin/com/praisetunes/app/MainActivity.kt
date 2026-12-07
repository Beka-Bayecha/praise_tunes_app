package com.praisetunes.app

import android.Manifest
import android.content.ContentUris
import android.content.Intent
import android.content.ContentValues
import android.content.pm.PackageManager
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import android.media.RingtoneManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileNotFoundException
import java.util.Locale

class MainActivity : AudioServiceActivity() {
    private val channelName = "com.praisetunes.app/music_library"
    private val permissionRequestCode = 4062
    private var pendingScanResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // On Android 12+ (API 31+) we use the SplashScreen API.
        // We do NOT set a custom exit-animation listener here — Flutter's engine
        // automatically signals the system to dismiss the splash screen when it
        // draws its first frame. Setting splashScreenView.remove() immediately
        // would race against the first Flutter frame and can expose a blank window.
        // The native splash shows a plain #14142B background (no static icon) so
        // the handoff to the Flutter WebView animated SVG is seamless.
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "scanDeviceMusic" -> scanWithPermission(result)
                    "setAsRingtone" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.error("invalid_path", "A music file is required.", null)
                        } else {
                            setAsRingtone(path, result)
                        }
                    }
                    "openAppSettings" -> {
                        startActivity(
                            Intent(
                                android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.parse("package:$packageName"),
                            ),
                        )
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun setAsRingtone(path: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.error(
                "unsupported_android_version",
                "Setting a ringtone requires Android 10 or later.",
                null,
            )
            return
        }
        if (!Settings.System.canWrite(this)) {
            startActivity(
                Intent(
                    Settings.ACTION_MANAGE_WRITE_SETTINGS,
                    Uri.parse("package:$packageName"),
                ),
            )
            result.error(
                "write_settings_required",
                "Allow PraiseTunes to modify system settings, then try again.",
                null,
            )
            return
        }
        Thread {
            var ringtoneUri: Uri? = null
            try {
                val sourceUri = Uri.parse(path)
                val sourceName = sourceUri.lastPathSegment.orEmpty()
                val extension = Regex("\\.[A-Za-z0-9]{2,5}$")
                    .find(sourceName)
                    ?.value
                    ?: ".mp3"
                val mimeType = contentResolver.getType(sourceUri) ?: "audio/mpeg"
                val values = ContentValues().apply {
                    put(MediaStore.MediaColumns.DISPLAY_NAME, "PraiseTunes_${System.currentTimeMillis()}$extension")
                    put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
                    put(MediaStore.Audio.Media.IS_RINGTONE, true)
                    put(MediaStore.Audio.Media.IS_NOTIFICATION, false)
                    put(MediaStore.Audio.Media.IS_ALARM, false)
                    put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_RINGTONES)
                }
                ringtoneUri = contentResolver.insert(
                    MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY),
                    values,
                ) ?: throw IllegalStateException("Could not create ringtone file.")

                val input = if (path.startsWith("content://")) {
                    contentResolver.openInputStream(sourceUri)
                } else {
                    val filePath = if (path.startsWith("file://")) sourceUri.path else path
                    filePath?.let { FileInputStream(File(it)) }
                } ?: throw IllegalStateException("Could not read the selected audio file.")
                input.use { source ->
                    val output = contentResolver.openOutputStream(ringtoneUri!!, "w")
                        ?: throw IllegalStateException("Could not write the ringtone file.")
                    output.use { source.copyTo(it) }
                }
                RingtoneManager.setActualDefaultRingtoneUri(
                    this,
                    RingtoneManager.TYPE_RINGTONE,
                    ringtoneUri,
                )
                result.success(null)
            } catch (error: Exception) {
                ringtoneUri?.let { contentResolver.delete(it, null, null) }
                result.error("ringtone_failed", error.message, null)
            }
        }.start()
    }

    private fun scanWithPermission(result: MethodChannel.Result) {
        val permission = if (Build.VERSION.SDK_INT >= 33) {
            Manifest.permission.READ_MEDIA_AUDIO
        } else {
            Manifest.permission.READ_EXTERNAL_STORAGE
        }
        if (Build.VERSION.SDK_INT < 23 ||
            checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED
        ) {
            result.success(queryDeviceMusic())
            return
        }
        if (pendingScanResult != null) {
            result.error("scan_in_progress", "A music scan is already in progress.", null)
            return
        }
        pendingScanResult = result
        requestPermissions(arrayOf(permission), permissionRequestCode)
    }

    @Deprecated("Deprecated in Android")
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != permissionRequestCode) return
        val result = pendingScanResult ?: return
        pendingScanResult = null
        if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
            try {
                result.success(queryDeviceMusic())
            } catch (error: SecurityException) {
                result.error("media_access_failed", error.message, null)
            }
        } else {
            result.error(
                "media_permission_denied",
                "Allow audio access to scan music on this device.",
                null,
            )
        }
    }

    private fun queryDeviceMusic(): List<Map<String, Any?>> {
        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.ALBUM_ID,
        )
        val cursor = contentResolver.query(
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
            projection,
            "${MediaStore.Audio.Media.IS_MUSIC} != 0",
            null,
            "${MediaStore.Audio.Media.TITLE} COLLATE NOCASE ASC",
        ) ?: return emptyList()

        val artworkByAlbum = mutableMapOf<Long, Pair<String?, String?>>()
        val songs = mutableListOf<Map<String, Any?>>()
        cursor.use {
            val idColumn = it.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val titleColumn = it.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val artistColumn = it.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val albumColumn = it.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
            val albumIdColumn = it.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM_ID)
            while (it.moveToNext()) {
                val id = it.getLong(idColumn)
                val albumId = it.getLong(albumIdColumn)
                val artwork = artworkByAlbum.getOrPut(albumId) {
                    readAlbumArtwork(albumId)
                }
                val title = it.getString(titleColumn)?.takeIf { value -> value.isNotBlank() }
                    ?: "Track $id"
                val artist = it.getString(artistColumn)
                    ?.takeIf { value -> value.isNotBlank() }
                    ?: "Unknown Artist"
                val album = it.getString(albumColumn)
                    ?.takeIf { value -> value.isNotBlank() }
                    ?: "Unknown album"
                songs.add(
                    mapOf(
                        "title" to title,
                        "artist" to artist,
                        "album" to album,
                        "category" to album,
                        "icon" to "♫",
                        "path" to ContentUris.withAppendedId(
                            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                            id,
                        ).toString(),
                        "artworkPath" to artwork.first,
                        "dominantColor" to artwork.second,
                    ),
                )
            }
        }
        return songs
    }

    private fun readAlbumArtwork(albumId: Long): Pair<String?, String?> {
        val artworkUri = ContentUris.withAppendedId(
            Uri.parse("content://media/external/audio/albumart"),
            albumId,
        )
        val bytes = try {
            contentResolver.openInputStream(artworkUri)?.use { it.readBytes() }
        } catch (_: FileNotFoundException) {
            null
        } ?: return null to null
        val options = BitmapFactory.Options().apply { inSampleSize = 8 }
        val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
            ?: return null to null
        val artworkFile = File(cacheDir, "praise_album_$albumId.jpg")
        val color = averageColor(bitmap)
        bitmap.recycle()
        if (!artworkFile.exists()) artworkFile.writeBytes(bytes)
        return artworkFile.absolutePath to color
    }

    private fun averageColor(bitmap: android.graphics.Bitmap): String {
        val step = (maxOf(bitmap.width, bitmap.height) / 24).coerceAtLeast(1)
        var red = 0L
        var green = 0L
        var blue = 0L
        var samples = 0L
        for (y in 0 until bitmap.height step step) {
            for (x in 0 until bitmap.width step step) {
                val color = bitmap.getPixel(x, y)
                red += (color shr 16) and 0xFF
                green += (color shr 8) and 0xFF
                blue += color and 0xFF
                samples++
            }
        }
        val average = ((red / samples) shl 16) or
            ((green / samples) shl 8) or
            (blue / samples)
        return String.format(Locale.US, "#%06X", average)
    }
}
