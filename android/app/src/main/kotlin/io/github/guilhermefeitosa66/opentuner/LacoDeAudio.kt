package io.github.guilhermefeitosa66.opentuner

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.os.Process
import kotlin.concurrent.thread

/**
 * Toca um trecho PCM (16 bits, mono) em laço, sem emenda.
 *
 * O MediaPlayer faz uma pausa de mais de 100 ms a cada volta ao começo do
 * arquivo. Aqui o som é um fluxo só: uma thread escreve as amostras uma atrás
 * da outra, e depois da última vem a primeira.
 *
 * Não pede o foco de áudio: toca junto com a música de outro app.
 */
class LacoDeAudio {
    private var execucao: Execucao? = null

    /** Começa a tocar o trecho do começo, cortando o que tocava antes. */
    fun tocar(pcm: ByteArray, taxa: Int) {
        parar()
        require(pcm.size >= BYTES_POR_AMOSTRA) { "trecho vazio" }
        execucao = Execucao(pcm, taxa).also { it.comecar() }
    }

    fun parar() {
        execucao?.parar()
        execucao = null
    }

    /** Onde o laço está no alto-falante, em microssegundos; null se não se sabe. */
    fun posicao(): Long? = execucao?.posicao()

    private class Execucao(private val pcm: ByteArray, private val taxa: Int) {
        private val faixa: AudioTrack = criarFaixa(taxa)
        private val marca = android.media.AudioTimestamp()

        // Quem mexe na faixa segura a trava: ela é liberada na outra thread.
        private val trava = Any()
        private var liberada = false

        @Volatile
        private var ativa = true

        fun comecar() {
            faixa.play()
            thread(name = "laco-de-audio") {
                Process.setThreadPriority(Process.THREAD_PRIORITY_URGENT_AUDIO)
                val bloco = taxa / 50 * BYTES_POR_AMOSTRA
                var i = 0
                while (ativa) {
                    val escritos = faixa.write(pcm, i, minOf(bloco, pcm.size - i))
                    if (escritos < 0) break
                    i = (i + escritos) % pcm.size
                }
                synchronized(trava) {
                    liberada = true
                    faixa.release()
                }
            }
        }

        fun parar() = synchronized(trava) {
            ativa = false
            if (!liberada) {
                // Corta na hora, e destrava a escrita que espera espaço.
                faixa.pause()
                faixa.flush()
            }
        }

        fun posicao(): Long? = synchronized(trava) {
            if (liberada || !faixa.getTimestamp(marca)) return null
            val desde = System.nanoTime() - marca.nanoTime
            val quadros = marca.framePosition + desde * taxa / 1_000_000_000L
            if (marca.framePosition <= 0 || quadros < 0) return null
            quadros % (pcm.size / BYTES_POR_AMOSTRA) * 1_000_000L / taxa
        }
    }

    private companion object {
        const val BYTES_POR_AMOSTRA = 2

        fun criarFaixa(taxa: Int): AudioTrack {
            val minimo = AudioTrack.getMinBufferSize(
                taxa,
                AudioFormat.CHANNEL_OUT_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
            )
            // Um quinto de segundo de folga para a thread, se o aparelho engasgar.
            val tamanho = maxOf(minimo * 2, taxa / 5 * BYTES_POR_AMOSTRA)
            return AudioTrack(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build(),
                AudioFormat.Builder()
                    .setSampleRate(taxa)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .build(),
                tamanho,
                AudioTrack.MODE_STREAM,
                android.media.AudioManager.AUDIO_SESSION_ID_GENERATE,
            )
        }
    }
}
