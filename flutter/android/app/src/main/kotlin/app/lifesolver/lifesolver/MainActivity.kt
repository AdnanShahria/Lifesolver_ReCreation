package app.lifesolver.lifesolver

import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.OpenableColumns
import android.provider.Settings
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import androidx.core.content.pm.PackageInfoCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import app.lifesolver.lifesolver.widgets.FocusFloatingOverlayService
import app.lifesolver.lifesolver.widgets.WidgetStore
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.PI
import kotlin.math.sin
import kotlin.random.Random

class MainActivity : FlutterActivity() {
    companion object {
        private const val UPDATER_CHANNEL = "app.lifesolver/updater"
        private const val AUDIO_CHANNEL = "app.lifesolver/audio"
        private const val INTENT_CHANNEL = "app.lifesolver/intents"
        private const val WIDGET_CHANNEL = "app.lifesolver/widgets"
    }

    private val audioEngine = FocusNativeAudioEngine()
    private var intentChannel: MethodChannel? = null
    private var widgetChannel: MethodChannel? = null
    private var pendingWidgetRoute: String? = null
    private val pendingSharedFiles = mutableListOf<Map<String, String>>()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        pendingWidgetRoute = intent?.getStringExtra("widget_route")
        handleIncomingIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val route = intent.getStringExtra("widget_route")
        if (!route.isNullOrBlank()) {
            widgetChannel?.invokeMethod("onWidgetRoute", route)
        }
        val extracted = handleIncomingIntent(intent)
        if (extracted.isNotEmpty()) {
            intentChannel?.invokeMethod("onSharedFiles", extracted)
            pendingSharedFiles.clear()
        }
    }

    private fun handleIncomingIntent(intent: Intent?): List<Map<String, String>> {
        if (intent == null) return emptyList()
        val action = intent.action ?: return emptyList()
        val uris = mutableListOf<Uri>()

        when (action) {
            Intent.ACTION_VIEW -> {
                intent.data?.let { uris.add(it) }
            }
            Intent.ACTION_SEND -> {
                val streamUri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
                }
                if (streamUri != null) uris.add(streamUri)
            }
            Intent.ACTION_SEND_MULTIPLE -> {
                val streamList = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
                }
                if (streamList != null) uris.addAll(streamList)
            }
            else -> return emptyList()
        }

        if (uris.isEmpty()) return emptyList()

        val sharedDir = File(cacheDir, "incoming_shared").apply {
            if (!exists()) mkdirs()
        }
        val results = mutableListOf<Map<String, String>>()

        for (uri in uris) {
            try {
                val displayName = resolveDisplayName(uri)
                val mimeType = contentResolver.getType(uri) ?: intent.type ?: "*/*"
                val safeName = displayName.replace(Regex("[\\\\/:*?\"<>|]"), "_")
                val destFile = File(sharedDir, "${System.currentTimeMillis()}_$safeName")

                contentResolver.openInputStream(uri)?.use { input ->
                    destFile.outputStream().use { output ->
                        input.copyTo(output)
                    }
                } ?: continue

                if (destFile.exists() && destFile.length() > 0) {
                    results.add(
                        mapOf(
                            "name" to displayName,
                            "path" to destFile.absolutePath,
                            "mimeType" to mimeType,
                        ),
                    )
                }
            } catch (_: Exception) {
                // Skip unreadable URIs
            }
        }

        if (results.isNotEmpty()) {
            pendingSharedFiles.addAll(results)
        }
        return results
    }

    private fun resolveDisplayName(uri: Uri): String {
        try {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0) {
                        val name = cursor.getString(idx)
                        if (!name.isNullOrBlank()) return name
                    }
                }
            }
        } catch (_: Exception) {
        }
        val lastSeg = uri.lastPathSegment
        if (!lastSeg.isNullOrBlank()) {
            val cleaned = lastSeg.substringAfterLast('/')
            if (cleaned.contains('.')) return cleaned
        }
        val mime = contentResolver.getType(uri)
        val ext = MimeTypeMap.getSingleton().getExtensionFromMimeType(mime) ?: "bin"
        return "shared_file_${System.currentTimeMillis()}.$ext"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            INTENT_CHANNEL,
        )
        intentChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialSharedFiles" -> {
                    val copy = pendingSharedFiles.toList()
                    pendingSharedFiles.clear()
                    result.success(copy)
                }
                "shareText" -> {
                    val text = call.argument<String>("text") ?: ""
                    val subject = call.argument<String>("subject")
                    if (text.isBlank()) {
                        result.error("INVALID_ARG", "text is required", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val sendIntent = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, text)
                            if (!subject.isNullOrBlank()) {
                                putExtra(Intent.EXTRA_SUBJECT, subject)
                            }
                        }
                        val chooser = Intent.createChooser(sendIntent, subject ?: "Share from LifeSolver")
                        chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(chooser)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SHARE_ERROR", e.message, null)
                    }
                }
                "shareFile" -> {
                    val filePath = call.argument<String>("filePath")
                    val mimeType = call.argument<String>("mimeType") ?: "*/*"
                    val title = call.argument<String>("title") ?: "Share file"
                    if (filePath.isNullOrBlank()) {
                        result.error("INVALID_ARG", "filePath is required", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val source = File(filePath)
                        if (!source.exists()) {
                            result.error("FILE_NOT_FOUND", "File not found: $filePath", null)
                            return@setMethodCallHandler
                        }
                        // Copy into cacheDir/shared_exports so FileProvider always has access
                        val exportDir = File(cacheDir, "shared_exports").apply {
                            if (!exists()) mkdirs()
                        }
                        val shareTarget = if (source.parentFile?.absolutePath == exportDir.absolutePath) {
                            source
                        } else {
                            File(exportDir, source.name).also { dest ->
                                source.copyTo(dest, overwrite = true)
                            }
                        }
                        val contentUri = FileProvider.getUriForFile(
                            this,
                            "$packageName.fileprovider",
                            shareTarget,
                        )
                        val sendIntent = Intent(Intent.ACTION_SEND).apply {
                            type = mimeType
                            putExtra(Intent.EXTRA_STREAM, contentUri)
                            putExtra(Intent.EXTRA_SUBJECT, title)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        val chooser = Intent.createChooser(sendIntent, title)
                        chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(chooser)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SHARE_FILE_ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            UPDATER_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAppInfo" -> {
                    try {
                        val pInfo = getSelfPackageInfo()
                        val versionName = pInfo.versionName ?: "3.2.2"
                        val buildNumber = PackageInfoCompat.getLongVersionCode(pInfo).toInt()
                        val updatesDir = File(cacheDir, "updates").apply {
                            if (!exists()) mkdirs()
                        }
                        val primaryAbi = Build.SUPPORTED_ABIS.firstOrNull() ?: "arm64-v8a"
                        val certSha256 = getSignatureSha256(pInfo)
                        result.success(
                            mapOf(
                                "version" to versionName,
                                "build" to buildNumber,
                                "updatesDir" to updatesDir.absolutePath,
                                "abi" to primaryAbi,
                                "certSha256" to certSha256,
                            ),
                        )
                    } catch (e: Exception) {
                        result.error("APP_INFO_ERROR", e.message, null)
                    }
                }

                "checkApkConflict" -> {
                    val filePath = call.argument<String>("filePath")
                    if (filePath.isNullOrBlank()) {
                        result.success(mapOf("signatureMismatch" to false, "versionConflict" to false))
                        return@setMethodCallHandler
                    }
                    try {
                        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                            PackageManager.GET_SIGNING_CERTIFICATES
                        } else {
                            @Suppress("DEPRECATION")
                            PackageManager.GET_SIGNATURES
                        }
                        val apkInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            packageManager.getPackageArchiveInfo(
                                filePath,
                                PackageManager.PackageInfoFlags.of(flags.toLong()),
                            )
                        } else {
                            @Suppress("DEPRECATION")
                            packageManager.getPackageArchiveInfo(filePath, flags)
                        }
                        val installedInfo = getSelfPackageInfo()
                        val installedSig = getSignatureSha256(installedInfo)
                        val apkSig = if (apkInfo != null) getSignatureSha256(apkInfo) else null
                        val installedCode = PackageInfoCompat.getLongVersionCode(installedInfo)
                        val apkCode = if (apkInfo != null) PackageInfoCompat.getLongVersionCode(apkInfo) else installedCode + 1

                        val sigMismatch = !installedSig.isNullOrBlank() &&
                            !apkSig.isNullOrBlank() &&
                            !installedSig.equals(apkSig, ignoreCase = true)
                        val verConflict = apkInfo != null && apkCode <= installedCode

                        result.success(
                            mapOf(
                                "signatureMismatch" to sigMismatch,
                                "versionConflict" to verConflict,
                                "installedCode" to installedCode,
                                "apkCode" to apkCode,
                            ),
                        )
                    } catch (_: Exception) {
                        result.success(mapOf("signatureMismatch" to false, "versionConflict" to false))
                    }
                }

                "installApk" -> {
                    val filePath = call.argument<String>("filePath")
                    if (filePath.isNullOrBlank()) {
                        result.error("INVALID_ARG", "filePath is required", null)
                        return@setMethodCallHandler
                    }
                    val file = File(filePath)
                    if (!file.exists()) {
                        result.error("FILE_NOT_FOUND", "APK file not found", null)
                        return@setMethodCallHandler
                    }

                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                        !packageManager.canRequestPackageInstalls()
                    ) {
                        val settingsIntent = Intent(
                            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:$packageName"),
                        ).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(settingsIntent)
                        result.success("needs_permission")
                        return@setMethodCallHandler
                    }

                    try {
                        val contentUri = FileProvider.getUriForFile(
                            this,
                            "$packageName.fileprovider",
                            file,
                        )
                        val installIntent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(
                                contentUri,
                                "application/vnd.android.package-archive",
                            )
                            addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_ACTIVITY_NEW_TASK or
                                    Intent.FLAG_ACTIVITY_CLEAR_TOP,
                            )
                        }
                        startActivity(installIntent)
                        result.success("started")
                    } catch (e: Exception) {
                        result.error("INSTALL_ERROR", e.message, null)
                    }
                }

                "uninstallSelf" -> {
                    try {
                        val intent = Intent(Intent.ACTION_DELETE).apply {
                            data = Uri.parse("package:$packageName")
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("UNINSTALL_ERROR", e.message, null)
                    }
                }

                "openUrl" -> {
                    val url = call.argument<String>("url")
                    if (url.isNullOrBlank()) {
                        result.error("INVALID_ARG", "url is required", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val browserIntent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(browserIntent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("OPEN_URL_ERROR", e.message, null)
                    }
                }

                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            AUDIO_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "applyMix" -> {
                    val mixMap = call.argument<Map<String, Any>>("mix") ?: emptyMap()
                    val muted = call.argument<Boolean>("muted") ?: false
                    val parsed = HashMap<String, Double>()
                    mixMap.forEach { (k, v) ->
                        if (v is Number) parsed[k] = v.toDouble().coerceIn(0.0, 1.0)
                    }
                    audioEngine.updateMix(parsed, muted)
                    result.success(true)
                }

                "setMuted" -> {
                    val muted = call.argument<Boolean>("muted") ?: false
                    audioEngine.setMuted(muted)
                    result.success(true)
                }

                "stopAll" -> {
                    audioEngine.stopAll()
                    result.success(true)
                }

                "playChime" -> {
                    val kind = call.argument<String>("kind") ?: "start"
                    audioEngine.playChime(kind)
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }

        val wChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            WIDGET_CHANNEL,
        )
        widgetChannel = wChannel
        wChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "updateFinance" -> {
                    WidgetStore.updateFinanceFromFlutter(
                        this,
                        call.argument<String>("currencySymbol") ?: "৳",
                        call.argument<Number>("netBalance")?.toDouble() ?: 0.0,
                        call.argument<Number>("todayIncome")?.toDouble() ?: 0.0,
                        call.argument<Number>("todayExpense")?.toDouble() ?: 0.0,
                        call.argument<Number>("budgetPct")?.toInt() ?: 0,
                    )
                    result.success(true)
                }
                "updatePlanner" -> {
                    WidgetStore.updatePlannerFromFlutter(
                        this,
                        call.argument<Number>("todayCount")?.toInt() ?: 0,
                        call.argument<Number>("overdueCount")?.toInt() ?: 0,
                        call.argument<String>("tasksJson") ?: "[]",
                    )
                    result.success(true)
                }
                "syncFocusState" -> {
                    val running = call.argument<Boolean>("running") ?: false
                    val mins = call.argument<Number>("minutes")?.toInt() ?: 25
                    val label = call.argument<String>("label") ?: "Focus Session"
                    if (running) {
                        WidgetStore.startOrResumeFocus(this, mins, label)
                    } else {
                        WidgetStore.setFocusPreset(this, mins)
                    }
                    FocusFloatingOverlayService.syncIfRunning(this)
                    result.success(true)
                }
                "consumePendingActions" -> {
                    result.success(WidgetStore.consumePendingActionsJson(this))
                }
                "consumeInitialRoute" -> {
                    val r = pendingWidgetRoute
                    pendingWidgetRoute = null
                    result.success(r)
                }
                "hasOverlayPermission" -> {
                    val ok = Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this)
                    result.success(ok)
                }
                "requestOverlayPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
                        val intent = Intent(
                            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:$packageName"),
                        ).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }
                        startActivity(intent)
                    }
                    result.success(true)
                }
                "startFloatingOverlay" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
                        result.success("needs_permission")
                        return@setMethodCallHandler
                    }
                    val mins = call.argument<Number>("minutes")?.toInt()
                    val label = call.argument<String>("label")
                    if (mins != null) {
                        WidgetStore.startOrResumeFocus(this, mins, label)
                    }
                    FocusFloatingOverlayService.start(this)
                    result.success("started")
                }
                "stopFloatingOverlay" -> {
                    FocusFloatingOverlayService.stop(this)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        audioEngine.stopAll()
        super.onDestroy()
    }

    private fun getSelfPackageInfo(): PackageInfo {
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            @Suppress("DEPRECATION")
            PackageManager.GET_SIGNATURES
        }
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.getPackageInfo(
                packageName,
                PackageManager.PackageInfoFlags.of(flags.toLong()),
            )
        } else {
            @Suppress("DEPRECATION")
            packageManager.getPackageInfo(packageName, flags)
        }
    }

    private fun getSignatureSha256(pInfo: PackageInfo): String? {
        return try {
            val sigBytes = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val signingInfo = pInfo.signingInfo ?: return null
                val sigs = if (signingInfo.hasMultipleSigners()) {
                    signingInfo.apkContentsSigners
                } else {
                    signingInfo.signingCertificateHistory
                }
                sigs.firstOrNull()?.toByteArray()
            } else {
                @Suppress("DEPRECATION")
                pInfo.signatures?.firstOrNull()?.toByteArray()
            } ?: return null

            val digest = MessageDigest.getInstance("SHA-256").digest(sigBytes)
            digest.joinToString("") { "%02x".format(it) }
        } catch (_: Exception) {
            null
        }
    }
}

/**
 * Zero-dependency procedural Android AudioTrack synthesizer for Focus OS.
 * Generates relaxing ambient soundscapes (rain, stream, fireplace, wind,
 * brown/pink/white noise, Tibetan bowl, lo-fi pad, alpha/beta/gamma binaural beats)
 * and tactile chimes 100% locally offline with zero external audio assets.
 */
private class FocusNativeAudioEngine {
    private val sampleRate = 22050
    private val running = AtomicBoolean(false)
    private var synthThread: Thread? = null
    private val volumes = ConcurrentHashMap<String, Double>()
    @Volatile private var muted = false

    fun updateMix(mix: Map<String, Double>, isMuted: Boolean) {
        muted = isMuted
        volumes.clear()
        var hasActive = false
        mix.forEach { (k, v) ->
            if (v > 0.01) {
                volumes[k] = v
                hasActive = true
            }
        }
        if (hasActive && !muted) {
            ensureRunning()
        } else if (!hasActive) {
            stopAll()
        }
    }

    fun setMuted(isMuted: Boolean) {
        muted = isMuted
        if (!muted && volumes.isNotEmpty()) {
            ensureRunning()
        }
    }

    fun stopAll() {
        running.set(false)
        synthThread = null
    }

    private fun ensureRunning() {
        if (running.getAndSet(true)) return
        val t = Thread {
            val frames = 1024
            val minBuf = AudioTrack.getMinBufferSize(
                sampleRate,
                AudioFormat.CHANNEL_OUT_STEREO,
                AudioFormat.ENCODING_PCM_16BIT,
            )
            val bufBytes = maxOf(minBuf, frames * 4 * 2)
            val track = try {
                AudioTrack.Builder()
                    .setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_MEDIA)
                            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                            .build(),
                    )
                    .setAudioFormat(
                        AudioFormat.Builder()
                            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                            .setSampleRate(sampleRate)
                            .setChannelMask(AudioFormat.CHANNEL_OUT_STEREO)
                            .build(),
                    )
                    .setBufferSizeInBytes(bufBytes)
                    .setTransferMode(AudioTrack.MODE_STREAM)
                    .build()
            } catch (_: Exception) {
                running.set(false)
                return@Thread
            }

            val pcm = ShortArray(frames * 2)
            val rng = Random(System.nanoTime())
            var sampleIndex = 0L
            var brownL = 0.0
            var brownR = 0.0
            var rainLpL = 0.0
            var rainLpR = 0.0
            var pinkB0 = 0.0
            var pinkB1 = 0.0
            var pinkB2 = 0.0
            var windLp = 0.0
            var streamLp = 0.0
            var fireLp = 0.0

            try {
                track.play()
                while (running.get()) {
                    if (muted || volumes.isEmpty()) {
                        Thread.sleep(60)
                        continue
                    }

                    val vPad = volumes["ambient_pad"] ?: 0.0
                    val vZen = volumes["zen_drone"] ?: 0.0
                    val vRain = volumes["rain"] ?: 0.0
                    val vStream = volumes["stream"] ?: 0.0
                    val vFire = volumes["fireplace"] ?: 0.0
                    val vWind = volumes["wind"] ?: 0.0
                    val vBrown = volumes["brown_noise"] ?: 0.0
                    val vPink = volumes["pink_noise"] ?: 0.0
                    val vWhite = volumes["white_noise"] ?: 0.0
                    val vGamma = volumes["binaural_gamma"] ?: 0.0
                    val vBeta = volumes["binaural_beta"] ?: 0.0
                    val vAlpha = volumes["binaural_alpha"] ?: 0.0

                    for (i in 0 until frames) {
                        val time = sampleIndex.toDouble() / sampleRate
                        sampleIndex++

                        val whiteL = rng.nextDouble() * 2.0 - 1.0
                        val whiteR = rng.nextDouble() * 2.0 - 1.0

                        brownL = (brownL + 0.025 * whiteL) / 1.025
                        brownR = (brownR + 0.025 * whiteR) / 1.025

                        pinkB0 = 0.997 * pinkB0 + whiteL * 0.029
                        pinkB1 = 0.985 * pinkB1 + whiteL * 0.032
                        pinkB2 = 0.950 * pinkB2 + whiteL * 0.048
                        val pink = (pinkB0 + pinkB1 + pinkB2 + whiteL * 0.02) * 0.65

                        var outL = 0.0
                        var outR = 0.0

                        if (vWhite > 0.01) {
                            outL += whiteL * 0.14 * vWhite
                            outR += whiteR * 0.14 * vWhite
                        }
                        if (vBrown > 0.01) {
                            outL += brownL * 1.45 * vBrown
                            outR += brownR * 1.45 * vBrown
                        }
                        if (vPink > 0.01) {
                            outL += pink * 0.45 * vPink
                            outR += pink * 0.45 * vPink
                        }
                        if (vRain > 0.01) {
                            val rainMod = 0.72 + 0.28 * sin(2.0 * PI * 0.16 * time)
                            rainLpL += (whiteL * 0.28 - rainLpL) * 0.34
                            rainLpR += (whiteR * 0.28 - rainLpR) * 0.34
                            val drop = if (rng.nextInt(900) == 0) (rng.nextDouble() - 0.5) * 0.25 else 0.0
                            outL += (rainLpL * rainMod + drop) * vRain
                            outR += (rainLpR * rainMod + drop) * vRain
                        }
                        if (vStream > 0.01) {
                            val mod = 0.6 + 0.4 * sin(2.0 * PI * 0.28 * time)
                            streamLp += (pink * 0.5 - streamLp) * (0.14 + 0.08 * mod)
                            outL += streamLp * 0.55 * vStream
                            outR += streamLp * 0.52 * vStream
                        }
                        if (vFire > 0.01) {
                            val crackle = if (rng.nextInt(1400) == 0) (rng.nextDouble() * 2.0 - 1.0) * 0.35 else 0.0
                            fireLp += (brownL * 1.1 - fireLp) * 0.18
                            outL += (fireLp + crackle) * 0.65 * vFire
                            outR += (fireLp + crackle * 0.85) * 0.65 * vFire
                        }
                        if (vWind > 0.01) {
                            val sweep = 0.04 + 0.07 * (0.5 + 0.5 * sin(2.0 * PI * 0.08 * time))
                            windLp += (brownL * 1.2 - windLp) * sweep
                            outL += windLp * 0.72 * vWind
                            outR += windLp * 0.68 * vWind
                        }
                        if (vPad > 0.01) {
                            val breath = 0.65 + 0.35 * sin(2.0 * PI * 0.09 * time)
                            val chord = (
                                sin(2.0 * PI * 130.81 * time) * 0.35 +
                                    sin(2.0 * PI * 196.00 * time) * 0.25 +
                                    sin(2.0 * PI * 246.94 * time) * 0.20 +
                                    sin(2.0 * PI * 329.63 * time) * 0.15
                                ) * 0.16 * breath
                            outL += chord * vPad
                            outR += chord * vPad
                        }
                        if (vZen > 0.01) {
                            val shimmer = 0.78 + 0.22 * sin(2.0 * PI * 0.14 * time)
                            val bowl = (
                                sin(2.0 * PI * 216.0 * time) * 0.55 +
                                    sin(2.0 * PI * 432.0 * time) * 0.30 +
                                    sin(2.0 * PI * 648.0 * time) * 0.12
                                ) * 0.16 * shimmer
                            outL += bowl * vZen
                            outR += bowl * vZen
                        }
                        if (vGamma > 0.01) {
                            outL += sin(2.0 * PI * 200.0 * time) * 0.11 * vGamma
                            outR += sin(2.0 * PI * 240.0 * time) * 0.11 * vGamma
                        }
                        if (vBeta > 0.01) {
                            outL += sin(2.0 * PI * 200.0 * time) * 0.11 * vBeta
                            outR += sin(2.0 * PI * 214.0 * time) * 0.11 * vBeta
                        }
                        if (vAlpha > 0.01) {
                            outL += sin(2.0 * PI * 200.0 * time) * 0.11 * vAlpha
                            outR += sin(2.0 * PI * 210.0 * time) * 0.11 * vAlpha
                        }

                        val clampedL = (outL * 0.75).coerceIn(-0.98, 0.98)
                        val clampedR = (outR * 0.75).coerceIn(-0.98, 0.98)
                        pcm[i * 2] = (clampedL * Short.MAX_VALUE).toInt().toShort()
                        pcm[i * 2 + 1] = (clampedR * Short.MAX_VALUE).toInt().toShort()
                    }

                    track.write(pcm, 0, pcm.size)
                }
            } catch (_: Exception) {
                // Stop gracefully if audio focus or track fails
            } finally {
                try {
                    track.stop()
                    track.release()
                } catch (_: Exception) {
                }
                running.set(false)
            }
        }
        t.isDaemon = true
        t.name = "FocusNativeAudioSynth"
        synthThread = t
        t.start()
    }

    fun playChime(kind: String) {
        val notes = when (kind) {
            "complete" -> doubleArrayOf(523.25, 659.25, 783.99)
            "stop" -> doubleArrayOf(329.63, 246.94)
            "pop" -> doubleArrayOf(640.0)
            "tick" -> doubleArrayOf(1100.0)
            else -> doubleArrayOf(392.0, 523.25) // start
        }
        val durationMs = when (kind) {
            "tick" -> 28
            "pop" -> 55
            "complete" -> 420
            else -> 260
        }
        Thread {
            val totalSamples = (sampleRate * durationMs) / 1000
            if (totalSamples <= 0) return@Thread
            val pcm = ShortArray(totalSamples)
            for (i in 0 until totalSamples) {
                val t = i.toDouble() / sampleRate
                val env = (1.0 - i.toDouble() / totalSamples).let { it * it }
                var sum = 0.0
                for (freq in notes) {
                    sum += sin(2.0 * PI * freq * t)
                }
                val v = (sum / notes.size) * env * 0.22
                pcm[i] = (v.coerceIn(-0.95, 0.95) * Short.MAX_VALUE).toInt().toShort()
            }
            try {
                val track = AudioTrack.Builder()
                    .setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build(),
                    )
                    .setAudioFormat(
                        AudioFormat.Builder()
                            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                            .setSampleRate(sampleRate)
                            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                            .build(),
                    )
                    .setBufferSizeInBytes(maxOf(2048, pcm.size * 2))
                    .setTransferMode(AudioTrack.MODE_STATIC)
                    .build()
                track.write(pcm, 0, pcm.size)
                track.play()
                Thread.sleep((durationMs + 60).toLong())
                track.stop()
                track.release()
            } catch (_: Exception) {
            }
        }.start()
    }
}
