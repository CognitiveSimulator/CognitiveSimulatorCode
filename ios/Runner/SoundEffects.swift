import AVFoundation
import Flutter

// Keep asset decoding, the audio graph and all playback on a single serial queue.
// No AVPlayer or per-clip AVAudioSession activation is needed for short PCM cues.
final class SoundEffects {
  private let queue = DispatchQueue(label: "cognitive_simulator.sfx", qos: .userInitiated)
  private var buffers: [String: AVAudioPCMBuffer] = [:]
  private var engine: AVAudioEngine?
  private var voices: [AVAudioPlayerNode] = []
  private var nextVoice = 0
  private var idleStop: DispatchWorkItem?

  static func register(with registrar: FlutterPluginRegistrar) {
    let effects = SoundEffects()
    let channel = FlutterMethodChannel(
      name: "cognitive_simulator/sfx", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      let method = call.method
      switch method {
      case "preload", "play":
        guard let path = call.arguments as? String else {
          result(FlutterError(code: "invalid_asset", message: "Missing audio path", details: nil))
          return
        }
        let key = registrar.lookupKey(forAsset: "assets/" + path)
        effects.queue.async {
          do {
            let buffer = try effects.load(key)
            if method == "play" { try effects.play(buffer) }
            DispatchQueue.main.async { result(nil) }
          } catch {
            DispatchQueue.main.async {
              result(FlutterError(code: "sfx_error", message: error.localizedDescription, details: path))
            }
          }
        }
      case "stop", "dispose":
        effects.queue.async {
          effects.stop()
          if method == "dispose" {
            effects.buffers.removeAll()
            effects.voices.removeAll()
            effects.engine = nil
          }
          DispatchQueue.main.async { result(nil) }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func load(_ key: String) throws -> AVAudioPCMBuffer {
    if let cached = buffers[key] { return cached }
    guard let url = Bundle.main.url(forResource: key, withExtension: nil) else {
      throw CocoaError(.fileNoSuchFile)
    }
    let file = try AVAudioFile(forReading: url)
    guard let frames = AVAudioFrameCount(exactly: file.length), frames > 0,
          let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frames)
    else { throw CocoaError(.fileReadCorruptFile) }
    try file.read(into: buffer)
    buffers[key] = buffer
    return buffer
  }

  private func play(_ buffer: AVAudioPCMBuffer) throws {
    // Defer starting the hardware until the first actual sound.
    let graph = engine ?? AVAudioEngine()
    if engine == nil {
      engine = graph
      for _ in 0..<4 {
        let voice = AVAudioPlayerNode()
        graph.attach(voice)
        graph.connect(voice, to: graph.mainMixerNode, format: buffer.format)
        voice.volume = 0.85
        voices.append(voice)
      }
    }

    let voice = voices[nextVoice]
    let format = voice.outputFormat(forBus: 0)
    guard format.channelCount == buffer.format.channelCount,
          format.sampleRate == buffer.format.sampleRate else {
      throw NSError(domain: "cognitive_simulator.sfx", code: 1,
                    userInfo: [NSLocalizedDescriptionKey: "Incompatible sound effect format"])
    }
    if !graph.isRunning { try graph.start() }
    nextVoice = (nextVoice + 1) % voices.count
    voice.stop()
    voice.scheduleBuffer(buffer, completionHandler: nil)
    voice.play()

    // Share the running engine across a burst, then release it while idle.
    idleStop?.cancel()
    let task = DispatchWorkItem { [weak self] in self?.stop() }
    idleStop = task
    let duration = Double(buffer.frameLength) / buffer.format.sampleRate
    queue.asyncAfter(deadline: .now() + duration + 3, execute: task)
  }

  private func stop() {
    idleStop?.cancel()
    idleStop = nil
    for voice in voices { voice.stop() }
    engine?.stop()
    nextVoice = 0
  }
}
