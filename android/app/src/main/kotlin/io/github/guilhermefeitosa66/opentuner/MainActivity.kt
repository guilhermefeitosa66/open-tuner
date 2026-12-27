package io.github.guilhermefeitosa66.opentuner

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val laco = LacoDeAudio()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "opentuner/laco")
            .setMethodCallHandler { chamada, resposta ->
                when (chamada.method) {
                    "tocar" -> try {
                        laco.tocar(chamada.argument("pcm")!!, chamada.argument("taxa")!!)
                        resposta.success(null)
                    } catch (erro: Exception) {
                        resposta.error("laco", erro.message, null)
                    }
                    "parar" -> {
                        laco.parar()
                        resposta.success(null)
                    }
                    "posicao" -> resposta.success(laco.posicao())
                    else -> resposta.notImplemented()
                }
            }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        laco.parar()
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
