package com.yinjunqian.studentscore

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.provider.OpenableColumns
import android.view.WindowManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * 应用入口 Activity。
 *
 * 除 Flutter 默认行为外：
 * - 把软键盘模式设为 ADJUST_RESIZE，避免新增/编辑学生时输入框被键盘遮挡；
 * - 通过 MethodChannel 提供系统分享与 SAF 文件选择，保持项目零第三方插件。
 */
class MainActivity : FlutterActivity() {
    private var pendingPickResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.setSoftInputMode(
            WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE or
                WindowManager.LayoutParams.SOFT_INPUT_STATE_UNSPECIFIED
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "shareFile" -> shareFile(call.argument("path"), call, result)
                "pickFile" -> pickFile(call, result)
                else -> result.notImplemented()
            }
        }
    }

    private fun shareFile(
        path: String?,
        call: io.flutter.plugin.common.MethodCall,
        result: MethodChannel.Result,
    ) {
        if (path.isNullOrBlank()) {
            result.error("bad_args", "缺少要分享的文件路径", null)
            return
        }
        try {
            val source = File(path)
            if (!source.exists()) {
                result.error("missing", "要分享的文件不存在", null)
                return
            }
            // FileProvider 只暴露缓存目录，避免把应用私有数据库目录整体暴露出去。
            val shareDir = File(cacheDir, "shared").apply { mkdirs() }
            val target = File(shareDir, source.name)
            source.copyTo(target, overwrite = true)
            val uri = FileProvider.getUriForFile(
                this,
                "${applicationContext.packageName}.fileprovider",
                target,
            )
            val mime = when (source.extension.lowercase()) {
                "csv" -> "text/csv"
                "json" -> "application/json"
                "pdf" -> "application/pdf"
                "png" -> "image/png"
                else -> "application/octet-stream"
            }
            val send = Intent(Intent.ACTION_SEND).apply {
                type = mime
                putExtra(Intent.EXTRA_STREAM, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                call.argument<String>("text")?.let { putExtra(Intent.EXTRA_TEXT, it) }
                call.argument<String>("subject")?.let { putExtra(Intent.EXTRA_SUBJECT, it) }
            }
            startActivity(Intent.createChooser(send, "分享文件"))
            result.success(true)
        } catch (e: Exception) {
            result.error("share_failed", e.message ?: "分享失败", null)
        }
    }

    private fun pickFile(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        if (pendingPickResult != null) {
            result.error("busy", "已有文件选择正在进行，请稍候", null)
            return
        }
        val extensions = call.argument<List<String>>("extensions") ?: emptyList()
        val mimeTypes = extensions.map {
            when (it.lowercase()) {
                "csv" -> "text/csv"
                "json" -> "application/json"
                else -> "*/*"
            }
        }.distinct().toTypedArray()
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(Intent.EXTRA_MIME_TYPES, mimeTypes)
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, false)
        }
        pendingPickResult = result
        try {
            startActivityForResult(intent, REQUEST_PICK)
        } catch (e: Exception) {
            pendingPickResult = null
            result.error("pick_failed", e.message ?: "无法打开文件选择器", null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_PICK) return
        val result = pendingPickResult ?: return
        pendingPickResult = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        try {
            val name = queryDisplayName(uri) ?: "import_${System.currentTimeMillis()}"
            val safeName = name.replace(Regex("[\\\\/:*?\"<>|]"), "_")
            val dir = File(cacheDir, "picked").apply { mkdirs() }
            val target = File(dir, safeName)
            contentResolver.openInputStream(uri)?.use { input ->
                target.outputStream().use { output -> input.copyTo(output) }
            }
            if (!target.exists() || target.length() == 0L) {
                result.error("read_failed", "所选文件为空或无法读取", null)
                return
            }
            result.success(target.absolutePath)
        } catch (e: Exception) {
            result.error("pick_failed", e.message ?: "读取所选文件失败", null)
        }
    }

    private fun queryDisplayName(uri: Uri): String? {
        contentResolver.query(
            uri,
            arrayOf(OpenableColumns.DISPLAY_NAME),
            null,
            null,
            null,
        )?.use { cursor ->
            if (cursor.moveToFirst()) {
                val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (index >= 0) return cursor.getString(index)
            }
        }
        return uri.lastPathSegment
    }

    companion object {
        private const val CHANNEL = "com.yinjunqian.studentscore/file_exchange"
        private const val REQUEST_PICK = 4107
    }
}
