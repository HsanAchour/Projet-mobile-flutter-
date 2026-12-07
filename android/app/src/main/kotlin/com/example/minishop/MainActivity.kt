package com.example.minishop

import android.content.ActivityNotFoundException
import android.content.Intent
import android.speech.RecognizerIntent
import android.speech.tts.TextToSpeech
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/**
 * Voix de l'assistant IA, sans plugin Flutter :
 * - "listen" : ouvre la reconnaissance vocale du système (RecognizerIntent),
 *   dans la langue demandée (fr-FR, ar-TN, en-US...), et renvoie le texte ;
 * - "speak"  : lit un texte avec TextToSpeech ;
 * - "stop"   : coupe la lecture.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "minishop/voice"
    private val speechRequest = 4242
    private var pendingResult: MethodChannel.Result? = null
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var pendingSpeech: Pair<String, String>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "listen" -> listen(call.argument<String>("locale"), result)
                    "speak" -> {
                        speak(call.argument<String>("text") ?: "", call.argument<String>("locale") ?: "fr-FR")
                        result.success(null)
                    }
                    "stop" -> {
                        tts?.stop()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun listen(locale: String?, result: MethodChannel.Result) {
        if (pendingResult != null) {
            result.error("busy", "Recognition already running", null)
            return
        }
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            putExtra(RecognizerIntent.EXTRA_PROMPT, "MiniShop")
            if (!locale.isNullOrEmpty()) putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale)
        }
        try {
            pendingResult = result
            @Suppress("DEPRECATION")
            startActivityForResult(intent, speechRequest)
        } catch (e: ActivityNotFoundException) {
            pendingResult = null
            result.error("unavailable", "No speech recognition service on this device", null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != speechRequest) return
        val text = if (resultCode == RESULT_OK) {
            data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull()
        } else null
        pendingResult?.success(text)
        pendingResult = null
    }

    private fun speak(text: String, locale: String) {
        if (text.isEmpty()) return
        val engine = tts
        if (engine == null || !ttsReady) {
            pendingSpeech = text to locale
            if (engine == null) {
                tts = TextToSpeech(this) { status ->
                    ttsReady = status == TextToSpeech.SUCCESS
                    pendingSpeech?.let { (t, l) -> if (ttsReady) speakNow(t, l) }
                    pendingSpeech = null
                }
            }
            return
        }
        speakNow(text, locale)
    }

    private fun speakNow(text: String, locale: String) {
        val engine = tts ?: return
        val wanted = Locale.forLanguageTag(locale)
        // ar-TN peut manquer : on retombe sur l'arabe standard, puis la langue de base
        val ok = engine.setLanguage(wanted)
        if (ok == TextToSpeech.LANG_MISSING_DATA || ok == TextToSpeech.LANG_NOT_SUPPORTED) {
            engine.setLanguage(Locale(wanted.language))
        }
        engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, "minishop-tts")
    }

    override fun onDestroy() {
        tts?.shutdown()
        super.onDestroy()
    }
}
