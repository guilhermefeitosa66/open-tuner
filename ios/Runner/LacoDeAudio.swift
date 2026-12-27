import AVFoundation
import Flutter
import QuartzCore

/// Toca um trecho PCM (16 bits, mono) em laço, sem emenda: o
/// `AVAudioPlayerNode` repete o buffer na amostra exata.
///
/// A sessão mistura com a música de outro app, sem abaixar o volume dela.
class LacoDeAudio {
  private var motor: AVAudioEngine?
  private var tocador: AVAudioPlayerNode?
  private var trecho: AVAudioPCMBuffer?
  private var observador: NSObjectProtocol?

  /// Quando o trecho começou, no relógio do aparelho, em segundos.
  private var inicio: Double = 0

  static func registrar(em mensageiro: FlutterBinaryMessenger) {
    let laco = LacoDeAudio()
    let canal = FlutterMethodChannel(name: "opentuner/laco", binaryMessenger: mensageiro)
    canal.setMethodCallHandler { chamada, resposta in
      switch chamada.method {
      case "tocar":
        guard let argumentos = chamada.arguments as? [String: Any],
          let pcm = argumentos["pcm"] as? FlutterStandardTypedData,
          let taxa = argumentos["taxa"] as? Int
        else {
          resposta(FlutterError(code: "laco", message: "argumentos inválidos", details: nil))
          return
        }
        do {
          try laco.tocar(pcm: pcm.data, taxa: Double(taxa))
          resposta(nil)
        } catch {
          laco.parar()
          resposta(FlutterError(code: "laco", message: error.localizedDescription, details: nil))
        }
      case "parar":
        laco.parar()
        resposta(nil)
      case "posicao":
        resposta(laco.posicao())
      default:
        resposta(FlutterMethodNotImplemented)
      }
    }
  }

  func tocar(pcm: Data, taxa: Double) throws {
    parar()
    let quadros = pcm.count / 2
    guard quadros > 0,
      let formato = AVAudioFormat(standardFormatWithSampleRate: taxa, channels: 1),
      let buffer = AVAudioPCMBuffer(
        pcmFormat: formato, frameCapacity: AVAudioFrameCount(quadros)),
      let saida = buffer.floatChannelData?[0]
    else { return }
    buffer.frameLength = AVAudioFrameCount(quadros)
    pcm.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
      for i in 0..<quadros {
        let amostra = Int16(
          littleEndian: bytes.loadUnaligned(fromByteOffset: i * 2, as: Int16.self))
        saida[i] = Float(amostra) / 32768
      }
    }

    let sessao = AVAudioSession.sharedInstance()
    try sessao.setCategory(.playback, mode: .default, options: [.mixWithOthers])
    try sessao.setActive(true)
    trecho = buffer
    try ligar(desde: 0)
  }

  /// Liga o motor com o laço a partir do quadro `desde`.
  private func ligar(desde: Int) throws {
    guard let trecho = trecho else { return }
    let motor = AVAudioEngine()
    let tocador = AVAudioPlayerNode()
    motor.attach(tocador)
    motor.connect(tocador, to: motor.mainMixerNode, format: trecho.format)
    try motor.start()
    if desde > 0, let resto = LacoDeAudio.recortar(trecho, desde: desde) {
      tocador.scheduleBuffer(resto, completionHandler: nil)
    }
    tocador.scheduleBuffer(trecho, at: nil, options: .loops, completionHandler: nil)
    tocador.play()
    inicio =
      CACurrentMediaTime() + AVAudioSession.sharedInstance().outputLatency
      - Double(desde) / trecho.format.sampleRate
    self.motor = motor
    self.tocador = tocador
    // Trocar a saída (plugar um fone) para o motor: liga de novo, no ponto em
    // que o ritmo estaria.
    observador = NotificationCenter.default.addObserver(
      forName: .AVAudioEngineConfigurationChange, object: motor, queue: .main
    ) { [weak self] _ in self?.religar() }
  }

  private func religar() {
    guard let trecho = trecho else { return }
    let decorrido = max(0, CACurrentMediaTime() - inicio)
    let quadro = Int(decorrido * trecho.format.sampleRate) % Int(trecho.frameLength)
    desligar()
    do {
      try ligar(desde: quadro)
    } catch {
      NSLog("metrônomo: não foi possível religar o som: \(error)")
    }
  }

  private static func recortar(_ buffer: AVAudioPCMBuffer, desde: Int) -> AVAudioPCMBuffer? {
    let quantos = Int(buffer.frameLength) - desde
    guard quantos > 0,
      let resto = AVAudioPCMBuffer(
        pcmFormat: buffer.format, frameCapacity: AVAudioFrameCount(quantos)),
      let de = buffer.floatChannelData?[0], let para = resto.floatChannelData?[0]
    else { return nil }
    resto.frameLength = AVAudioFrameCount(quantos)
    para.update(from: de + desde, count: quantos)
    return resto
  }

  private func desligar() {
    if let observador = observador {
      NotificationCenter.default.removeObserver(observador)
    }
    observador = nil
    tocador?.stop()
    motor?.stop()
    tocador = nil
    motor = nil
  }

  func parar() {
    desligar()
    trecho = nil
  }

  /// Onde o laço está no alto-falante, em microssegundos.
  func posicao() -> Int? {
    guard let trecho = trecho, let motor = motor, motor.isRunning else { return nil }
    let decorrido = CACurrentMediaTime() - inicio
    guard decorrido >= 0 else { return nil }
    let duracao = Double(trecho.frameLength) / trecho.format.sampleRate
    return Int(decorrido.truncatingRemainder(dividingBy: duracao) * 1_000_000)
  }
}
