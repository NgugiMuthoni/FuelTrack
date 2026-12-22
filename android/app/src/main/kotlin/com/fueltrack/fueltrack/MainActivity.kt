package com.fueltrack.fueltrack

import android.Manifest
import android.content.ContentValues
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

private const val DEVICE_STORAGE_CHANNEL = "com.fueltrack/device_storage"
private const val WRITE_STORAGE_REQUEST = 4201

class MainActivity : FlutterActivity() {
    private data class PendingExport(
        val fileName: String,
        val mimeType: String,
        val bytes: ByteArray,
        val result: MethodChannel.Result,
    )

    private var pendingExport: PendingExport? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DEVICE_STORAGE_CHANNEL,
        ).setMethodCallHandler { call, result ->
            if (call.method != "saveToDevice") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val fileName = call.argument<String>("fileName")
            val mimeType = call.argument<String>("mimeType")
            val bytes = call.argument<ByteArray>("bytes")
            if (fileName.isNullOrBlank() || mimeType.isNullOrBlank() || bytes == null) {
                result.error("invalid_file", "File name, type, and bytes are required", null)
                return@setMethodCallHandler
            }

            val export = PendingExport(fileName, mimeType, bytes, result)
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q &&
                ContextCompat.checkSelfPermission(
                    this,
                    Manifest.permission.WRITE_EXTERNAL_STORAGE,
                ) != PackageManager.PERMISSION_GRANTED
            ) {
                if (pendingExport != null) {
                    result.error("save_in_progress", "Another file is being saved", null)
                    return@setMethodCallHandler
                }
                pendingExport = export
                requestPermissions(
                    arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
                    WRITE_STORAGE_REQUEST,
                )
                return@setMethodCallHandler
            }

            saveExport(export)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != WRITE_STORAGE_REQUEST) return

        val export = pendingExport ?: return
        pendingExport = null
        if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
            saveExport(export)
        } else {
            export.result.error(
                "permission_denied",
                "Storage permission is required to save this file",
                null,
            )
        }
    }

    private fun saveExport(export: PendingExport) {
        try {
            val savedLocation = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                saveWithMediaStore(export)
            } else {
                saveToLegacyPublicDirectory(export)
            }
            export.result.success(savedLocation)
        } catch (error: Exception) {
            export.result.error("save_failed", error.message, null)
        }
    }

    private fun saveWithMediaStore(export: PendingExport): String {
        val isImage = export.mimeType.startsWith("image/")
        val collection: Uri = if (isImage) {
            MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        } else {
            MediaStore.Downloads.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        }
        val relativeDirectory = if (isImage) {
            "${Environment.DIRECTORY_PICTURES}/FuelTrack"
        } else {
            "${Environment.DIRECTORY_DOWNLOADS}/FuelTrack"
        }
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, export.fileName)
            put(MediaStore.MediaColumns.MIME_TYPE, export.mimeType)
            put(MediaStore.MediaColumns.RELATIVE_PATH, relativeDirectory)
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val uri = contentResolver.insert(collection, values)
            ?: throw IOException("Could not create the file in device storage")
        try {
            contentResolver.openOutputStream(uri)?.use { output ->
                output.write(export.bytes)
            } ?: throw IOException("Could not write the file to device storage")
            val readyValues = ContentValues().apply {
                put(MediaStore.MediaColumns.IS_PENDING, 0)
            }
            if (contentResolver.update(uri, readyValues, null, null) == 0) {
                throw IOException("Could not finalize the exported file")
            }
            return uri.toString()
        } catch (error: Exception) {
            contentResolver.delete(uri, null, null)
            throw error
        }
    }

    @Suppress("DEPRECATION")
    private fun saveToLegacyPublicDirectory(export: PendingExport): String {
        val baseDirectory = if (export.mimeType.startsWith("image/")) {
            Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES)
        } else {
            Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
        }
        val directory = File(baseDirectory, "FuelTrack")
        if (!directory.exists() && !directory.mkdirs()) {
            throw IOException("Could not create the FuelTrack export folder")
        }
        val file = nextAvailableFile(directory, export.fileName)
        file.writeBytes(export.bytes)
        return file.absolutePath
    }

    private fun nextAvailableFile(directory: File, requestedName: String): File {
        val extensionStart = requestedName.lastIndexOf('.').takeIf { it > 0 }
            ?: requestedName.length
        val name = requestedName.substring(0, extensionStart)
        val extension = requestedName.substring(extensionStart)
        var candidate = File(directory, requestedName)
        var suffix = 2
        while (candidate.exists()) {
            candidate = File(directory, "$name ($suffix)$extension")
            suffix++
        }
        return candidate
    }
}
