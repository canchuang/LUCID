import Foundation
import Combine
import Speech
import AVFoundation

/// 音频线程与主线程之间的音量桥。
/// 音频 tap 只在这个对象里写 RMS，绝不触碰 @MainActor 的 VoiceController；
/// 主线程用一个低频 ticker 读取它来驱动动效和静音判断，避免 actor 隔离回归。
private final class AudioLevelHolder: @unchecked Sendable {
    private let lock = NSLock()
    private var smoothed: Float = 0

    func update(from buffer: AVAudioPCMBuffer) {
        guard let channel = buffer.floatChannelData?[0] else { return }
        let count = Int(buffer.frameLength)
        guard count > 0 else { return }
        var sum: Float = 0
        for i in 0..<count {
            let sample = channel[i]
            sum += sample * sample
        }
        let rms = sqrt(sum / Float(count))
        let db = 20 * log10(max(rms, 1e-7))
        // 约 -50…0 dBFS 映射到 0…1，再做简单平滑。
        let normalized = max(0, min(1, (db + 50) / 50))
        lock.lock()
        smoothed = smoothed * 0.55 + normalized * 0.45
        lock.unlock()
    }

    func read() -> Float {
        lock.lock(); defer { lock.unlock() }
        return smoothed
    }

    func reset() {
        lock.lock(); smoothed = 0; lock.unlock()
    }
}

@MainActor
final class VoiceController: ObservableObject {
    enum State: Equatable { case idle, preparing, recording, finishing }

    // 可调参数：不同设备麦克风增益不同，必要时只调这里。
    private enum Tuning {
        static let speechThresholdFloor: Float = 0.16   // 静音门限下限
        static let voicedSecondsToConfirm: Double = 0.22 // 连续有声多久才算“开口”
        static let silenceSecondsToEnd: Double = 2.0     // 开口后静音多久自动结束
        static let initialWaitHintSeconds: Double = 8.0  // 未开口的首个提示时间
        static let finalRecognitionTimeout: Double = 1.6 // endAudio 后等待 final 的上限
        static let tick: Double = 0.08                    // 主线程音量刷新/静音累计步长
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var message: String?
    @Published private(set) var permissionDenied = false
    @Published private(set) var audioLevel: Float = 0

    private let engine = AVAudioEngine()
    private let levelHolder = AudioLevelHolder()
    private var task: SFSpeechRecognitionTask?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var tapInstalled = false
    private var audioSessionActive = false
    private var generation = 0

    private var levelTask: Task<Void, Never>?
    private var initialWaitTask: Task<Void, Never>?
    private var finalTimeoutTask: Task<Void, Never>?
    private var timeLimitTask: Task<Void, Never>?

    private var onTextHandler: (@MainActor (String) -> Void)?
    private var latestText = ""
    private var hasSpoken = false
    private var silenceAccumulator: Double = 0
    private var voicedAccumulator: Double = 0
    private var noiseFloor: Float = 0.06
    private var hintedInitialWait = false

    var isBusy: Bool { state != .idle }
    var isRecording: Bool { state == .recording }

    // MARK: - Start
    func start(onText: @escaping @MainActor (String) -> Void) async {
        guard state == .idle else { return }
        generation += 1
        let token = generation
        onTextHandler = onText
        latestText = ""
        hasSpoken = false
        silenceAccumulator = 0
        voicedAccumulator = 0
        noiseFloor = 0.06
        hintedInitialWait = false
        levelHolder.reset()
        audioLevel = 0
        state = .preparing
        message = nil
        permissionDenied = false

        let microphoneAllowed = await AVAudioApplication.requestRecordPermission()
        guard generation == token, !Task.isCancelled else { return }
        guard microphoneAllowed else {
            permissionDenied = true
            fail("没有麦克风权限。你仍然可以直接打字，或在系统设置中开启权限。")
            return
        }

        let authorization: SFSpeechRecognizerAuthorizationStatus = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
        guard generation == token, !Task.isCancelled else { return }
        guard authorization == .authorized else {
            permissionDenied = true
            fail("语音识别未获授权。已输入的内容会保留，可以继续打字。")
            return
        }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN")), recognizer.isAvailable else {
            fail("中文语音识别暂时不可用，请稍后再试。")
            return
        }
        // 不静默切换到在线识别；设备端能力不满足时明确回退到文字输入。
        guard recognizer.supportsOnDeviceRecognition else {
            fail("此设备当前不支持中文设备端识别。可以继续打字或使用键盘听写。")
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true)
            audioSessionActive = true
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.channelCount > 0, format.sampleRate > 0 else {
                fail("没有可用的音频输入设备。")
                return
            }

            let recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
            recognitionRequest.shouldReportPartialResults = true
            recognitionRequest.requiresOnDeviceRecognition = true
            recognitionRequest.taskHint = .dictation
            request = recognitionRequest

            // 音频回调只追加缓冲 + 写音量桥，不在音频线程操作 SwiftUI / @MainActor 状态。
            let holder = levelHolder
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                recognitionRequest.append(buffer)
                holder.update(from: buffer)
            }
            tapInstalled = true
            task = recognizer.recognitionTask(with: recognitionRequest) { [weak self] result, error in
                let text = result?.bestTranscription.formattedString
                let finished = result?.isFinal ?? false
                let errorText = error?.localizedDescription
                Task { @MainActor [weak self] in
                    guard let self, self.generation == token else { return }
                    if let text, !text.isEmpty {
                        self.latestText = text
                        self.onTextHandler?(text)
                    }
                    if finished {
                        self.complete(token: token)
                    } else if let errorText {
                        if self.state == .finishing { self.complete(token: token) }
                        else { self.fail("识别已停止：\(errorText)") }
                    }
                }
            }
            engine.prepare()
            try engine.start()
            state = .recording
            startLevelTicker(token: token)
            startInitialWaitHint(token: token)
            timeLimitTask = Task { @MainActor [weak self] in
                do { try await Task.sleep(for: .seconds(180)) } catch { return }
                guard let self, self.generation == token, self.state == .recording else { return }
                self.message = "这次语音已到 3 分钟，已识别的文字保留。可以继续打字或再说一段。"
                self.finish()
            }
        } catch {
            fail("无法开始录音：\(error.localizedDescription)")
        }
    }

    // MARK: - 主线程音量 ticker / 静音判定
    private func startLevelTicker(token: Int) {
        levelTask?.cancel()
        levelTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(Int(Tuning.tick * 1000))) } catch { return }
                guard let self, self.generation == token, self.state == .recording else { return }
                let level = self.levelHolder.read()
                self.audioLevel = level
                self.processLevel(level, delta: Tuning.tick)
            }
        }
    }

    private func processLevel(_ level: Float, delta: Double) {
        let threshold = max(Tuning.speechThresholdFloor, noiseFloor * 2.2 + 0.03)
        if level > threshold {
            // 开口后任何有效音频活动都重新计时，必须连续安静两秒。
            if hasSpoken { silenceAccumulator = 0 }
            voicedAccumulator += delta
            if voicedAccumulator >= Tuning.voicedSecondsToConfirm {
                if !hasSpoken {
                    hasSpoken = true
                    if !permissionDenied { message = nil }
                    hintedInitialWait = false
                }
                silenceAccumulator = 0
            }
        } else {
            voicedAccumulator = max(0, voicedAccumulator - delta)
            if hasSpoken { silenceAccumulator += delta }
            // 只在未开口阶段缓慢学习环境噪声底。
            if !hasSpoken { noiseFloor = noiseFloor * 0.98 + level * 0.02 }
        }
        if hasSpoken && silenceAccumulator >= Tuning.silenceSecondsToEnd {
            finish()
        }
    }

    private func startInitialWaitHint(token: Int) {
        initialWaitTask?.cancel()
        initialWaitTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(Tuning.initialWaitHintSeconds)) } catch { return }
            guard let self, self.generation == token, self.state == .recording, !self.hasSpoken else { return }
            self.hintedInitialWait = true
            self.message = "还没听到声音。可以对着麦克风说话，或轻点麦克风结束、改用键盘输入。"
        }
    }

    // MARK: - 结束
    /// 手动停止：先 endAudio，短暂等待 final 识别再清理，保留已识别的文字。
    func stop() {
        switch state {
        case .preparing:
            cancel()
        case .recording:
            finish()
        case .finishing, .idle:
            break
        }
    }

    /// 立即彻底清理（离开页面 / 取消 / 切后台 / 改用键盘）。丢弃迟到的识别回调。
    func cancel() {
        generation += 1
        cleanupEverything()
        state = .idle
        message = nil
    }

    private func finish() {
        guard state == .recording else {
            if state == .preparing { cancel() }
            return
        }
        let token = generation
        timeLimitTask?.cancel(); timeLimitTask = nil
        levelTask?.cancel(); levelTask = nil
        initialWaitTask?.cancel(); initialWaitTask = nil
        // 先摘 tap 再停引擎，避免移除已停引擎上的 tap。
        if tapInstalled {
            engine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        if engine.isRunning { engine.stop() }
        audioLevel = 0
        state = .finishing
        // 保留 task / request，让系统吐出 final 结果；有界超时后保留 partial。
        request?.endAudio()
        finalTimeoutTask?.cancel()
        finalTimeoutTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(Tuning.finalRecognitionTimeout)) } catch { return }
            guard let self, self.generation == token, self.state == .finishing else { return }
            self.complete(token: token)
        }
    }

    private func complete(token: Int) {
        guard generation == token, state != .idle else { return }
        generation += 1
        cleanupEverything()
        state = .idle
    }

    private func fail(_ text: String) {
        generation += 1
        cleanupEverything()
        state = .idle
        message = text
    }

    private func cleanupEverything() {
        timeLimitTask?.cancel(); timeLimitTask = nil
        levelTask?.cancel(); levelTask = nil
        initialWaitTask?.cancel(); initialWaitTask = nil
        finalTimeoutTask?.cancel(); finalTimeoutTask = nil
        if tapInstalled {
            engine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        if engine.isRunning { engine.stop() }
        request?.endAudio()
        task?.cancel(); task = nil
        request = nil
        if audioSessionActive {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            audioSessionActive = false
        }
        levelHolder.reset()
        audioLevel = 0
        latestText = ""
        hasSpoken = false
        silenceAccumulator = 0
        voicedAccumulator = 0
        onTextHandler = nil
    }
}
