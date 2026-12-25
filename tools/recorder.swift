import AppKit
@preconcurrency import AVFoundation
import CoreGraphics
import CoreMedia
import Foundation
@preconcurrency import ScreenCaptureKit

// MARK: - JSON Event Output

func emitJSON(_ obj: [String: Any]) {
    guard let data = try? JSONSerialization.data(withJSONObject: obj, options: []),
          let str = String(data: data, encoding: .utf8) else {
        return
    }
    print(str)
    fflush(stdout)
}

func emitError(code: String, message: String, exitCode: Int32 = 1) -> Never {
    emitJSON([
        "event": "error",
        "code": code,
        "message": message,
    ])
    exit(exitCode)
}

// MARK: - CLI Options

struct Options {
    var outputPath: String = ""
    var audioDeviceName: String = "USB Audio CODEC"
    var windowTitle: String = "Cadenza"
    var windowX: Double? = nil
    var windowY: Double? = nil
    var windowW: Double? = nil
    var windowH: Double? = nil
    var innerW: Double? = nil
    var innerH: Double? = nil
    var dpr: Double? = nil
    var cropX: Double? = nil
    var cropY: Double? = nil
    var cropW: Double? = nil
    var cropH: Double? = nil
    var fps: Int = 60
    var listDevices: Bool = false
}

func parseOptions() -> Options {
    var opts = Options()
    let args = CommandLine.arguments
    var i = 1
    while i < args.count {
        let arg = args[i]
        func nextVal() -> String? {
            if i + 1 < args.count {
                i += 1
                return args[i]
            }
            return nil
        }
        switch arg {
        case "--output":
            opts.outputPath = nextVal() ?? ""
        case "--audio-device":
            if let v = nextVal(), !v.isEmpty { opts.audioDeviceName = v }
        case "--window-title":
            if let v = nextVal(), !v.isEmpty { opts.windowTitle = v }
        case "--window-x":
            opts.windowX = nextVal().flatMap(Double.init)
        case "--window-y":
            opts.windowY = nextVal().flatMap(Double.init)
        case "--window-w":
            opts.windowW = nextVal().flatMap(Double.init)
        case "--window-h":
            opts.windowH = nextVal().flatMap(Double.init)
        case "--inner-w":
            opts.innerW = nextVal().flatMap(Double.init)
        case "--inner-h":
            opts.innerH = nextVal().flatMap(Double.init)
        case "--dpr":
            opts.dpr = nextVal().flatMap(Double.init)
        case "--crop-x":
            opts.cropX = nextVal().flatMap(Double.init)
        case "--crop-y":
            opts.cropY = nextVal().flatMap(Double.init)
        case "--crop-w":
            opts.cropW = nextVal().flatMap(Double.init)
        case "--crop-h":
            opts.cropH = nextVal().flatMap(Double.init)
        case "--fps":
            if let v = nextVal().flatMap(Int.init) {
                opts.fps = max(15, min(60, v))
            }
        case "--list-devices":
            opts.listDevices = true
        default:
            break
        }
        i += 1
    }
    return opts
}

// MARK: - Device & Window Discovery

let BROWSER_BUNDLE_IDS: Set<String> = [
    "com.google.Chrome",
    "com.google.Chrome.canary",
    "com.apple.Safari",
    "com.apple.SafariTechnologyPreview",
    "org.mozilla.firefox",
    "company.thebrowser.Browser",
    "com.brave.Browser",
    "com.microsoft.edgemac",
    "com.vivaldi.Vivaldi",
    "com.operasoftware.Opera",
    "app.zen-browser.zen",
    "com.kagi.kagimacOS",
]

func listAudioInputs() -> [AVCaptureDevice] {
    let session = AVCaptureDevice.DiscoverySession(
        deviceTypes: [.microphone, .external],
        mediaType: .audio,
        position: .unspecified
    )
    return session.devices
}

func selectAudioDevice(named target: String) -> AVCaptureDevice? {
    let devices = listAudioInputs()
    let lower = target.lowercased()
    if let exact = devices.first(where: { $0.localizedName.lowercased() == lower }) {
        return exact
    }
    if let partial = devices.first(where: { $0.localizedName.lowercased().contains(lower) }) {
        return partial
    }
    return AVCaptureDevice.default(for: .audio)
}

func selectTargetWindow(from windows: [SCWindow], opts: Options) -> (SCWindow, Int)? {
    let titleLower = opts.windowTitle.lowercased()
    var bestWin: SCWindow? = nil
    var bestScore = Int.min

    for win in windows {
        guard win.windowLayer == 0 else { continue }
        guard win.frame.width >= 300, win.frame.height >= 200 else { continue }
        guard let app = win.owningApplication else { continue }
        let bundleId = app.bundleIdentifier
        let title = (win.title ?? "").lowercased()
        let isBrowser = BROWSER_BUNDLE_IDS.contains(bundleId)
        let titleMatch = !titleLower.isEmpty && title.contains(titleLower)

        var score = 0
        if isBrowser { score += 100 }
        if titleMatch { score += 80 }
        if title.contains("live dashboard") { score += 40 }
        if win.isOnScreen { score += 10 }

        var geomMatch = false
        if let wx = opts.windowX, let wy = opts.windowY,
           let ww = opts.windowW, let wh = opts.windowH,
           ww >= 200, wh >= 200 {
            let dx = abs(Double(win.frame.origin.x) - wx)
            let dy = abs(Double(win.frame.origin.y) - wy)
            let dw = abs(Double(win.frame.size.width) - ww)
            let dh = abs(Double(win.frame.size.height) - wh)
            let err = dx + dy + dw + dh
            if err < 40 {
                score += 60
                geomMatch = true
            } else if err < 120 {
                score += 35
                geomMatch = true
            } else if err < 260 {
                score += 10
            } else {
                score -= 40
            }
        }

        if !(titleMatch || (isBrowser && geomMatch)) {
            continue
        }
        if score > bestScore {
            bestScore = score
            bestWin = win
        }
    }
    if let w = bestWin {
        return (w, bestScore)
    }
    return nil
}

// MARK: - Permissions

func ensureScreenPermission() {
    if CGPreflightScreenCaptureAccess() {
        return
    }
    _ = CGRequestScreenCaptureAccess()
    emitError(
        code: "screen_permission",
        message: "Screen Recording permission is required. Open System Settings -> Privacy & Security -> Screen & System Audio Recording, allow access for Cadenza/Terminal, then restart the dashboard server and try again."
    )
}

func ensureMicPermission(completion: @escaping (Bool) -> Void) {
    let status = AVCaptureDevice.authorizationStatus(for: .audio)
    switch status {
    case .authorized:
        completion(true)
    case .notDetermined:
        AVCaptureDevice.requestAccess(for: .audio) { granted in
            completion(granted)
        }
    default:
        completion(false)
    }
}

// MARK: - Recorder Session

@available(macOS 15.0, *)
final class RecorderSession: NSObject, SCStreamDelegate, SCRecordingOutputDelegate {
    let opts: Options
    var stream: SCStream?
    var recordingOutput: SCRecordingOutput?
    var isStopping = false
    var didFinish = false
    var didStart = false
    var sigIntSource: DispatchSourceSignal?
    var sigTermSource: DispatchSourceSignal?
    var finishTimeoutWorkItem: DispatchWorkItem?
    var resolvedWindowTitle: String = ""
    var resolvedWindowApp: String = ""
    var resolvedAudioDevice: String = ""
    var resolvedWidth: Int = 0
    var resolvedHeight: Int = 0
    var resolvedCropX: Double = 0
    var resolvedCropY: Double = 0
    var resolvedCropW: Double = 0
    var resolvedCropH: Double = 0
    var resolvedBackingScale: Double = 1.0
    var resolvedBrowserZoom: Double = 1.0

    init(opts: Options) {
        self.opts = opts
    }

    func installSignalHandlers() {
        signal(SIGINT, SIG_IGN)
        signal(SIGTERM, SIG_IGN)

        let intSrc = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
        intSrc.setEventHandler { [weak self] in
            self?.requestStop()
        }
        intSrc.resume()
        self.sigIntSource = intSrc

        let termSrc = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        termSrc.setEventHandler { [weak self] in
            self?.requestStop()
        }
        termSrc.resume()
        self.sigTermSource = termSrc
    }

    func startStdinListener() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            while let line = readLine(strippingNewline: true) {
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if trimmed == "stop" || trimmed == "quit" {
                    DispatchQueue.main.async {
                        self?.requestStop()
                    }
                    return
                }
            }
            // EOF on stdin -> stop gracefully
            DispatchQueue.main.async {
                self?.requestStop()
            }
        }
    }

    func start() {
        guard !opts.outputPath.isEmpty else {
            emitError(code: "invalid_args", message: "Missing required --output <path> argument.")
        }

        let outputURL = URL(fileURLWithPath: opts.outputPath)
        let parentDir = outputURL.deletingLastPathComponent()
        do {
            try FileManager.default.createDirectory(at: parentDir, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: outputURL.path) {
                try FileManager.default.removeItem(at: outputURL)
            }
        } catch {
            emitError(code: "output_error", message: "Cannot prepare output file: \(error.localizedDescription)")
        }

        installSignalHandlers()
        startStdinListener()

        SCShareableContent.getExcludingDesktopWindows(false, onScreenWindowsOnly: false) { [weak self] content, error in
            guard let self = self else { return }
            if let error = error {
                emitError(code: "window_query_failed", message: "Failed to query windows: \(error.localizedDescription)")
            }
            guard let content = content else {
                emitError(code: "window_query_failed", message: "No shareable screen content available.")
            }
            guard let (targetWin, _) = selectTargetWindow(from: content.windows, opts: self.opts) else {
                emitError(
                    code: "window_not_found",
                    message: "Could not find an on-screen browser window for Cadenza (title matching \"\(self.opts.windowTitle)\"). Make sure the Cadenza dashboard tab is visible in its window and try again."
                )
            }
            guard let audioDevice = selectAudioDevice(named: self.opts.audioDeviceName) else {
                emitError(
                    code: "audio_device_not_found",
                    message: "Could not find audio input device \"\(self.opts.audioDeviceName)\" or a default audio input."
                )
            }

            let filter = SCContentFilter(desktopIndependentWindow: targetWin)
            let config = SCStreamConfiguration()

            let winW = Double(targetWin.frame.width)
            let winH = Double(targetWin.frame.height)
            let backingScale = max(1.0, Double(filter.pointPixelScale))
            var cropX = 0.0
            var cropY = 0.0
            var cropW = winW
            var cropH = winH
            var browserZoom = 1.0
            if let iwOpt = self.opts.innerW, let ihOpt = self.opts.innerH, iwOpt > 0, ihOpt > 0 {
                let rawZoom = (self.opts.dpr != nil && self.opts.dpr! > 0) ? (self.opts.dpr! / backingScale) : 1.0
                browserZoom = max(0.25, min(6.0, rawZoom))
                let vpW = min(winW, max(64.0, iwOpt * browserZoom))
                let vpH = min(winH, max(64.0, ihOpt * browserZoom))
                let widthDiff = max(0.0, winW - vpW)
                let cx = (widthDiff > 0 && widthDiff <= 12.0) ? round(widthDiff / 2.0) : 0.0
                let cy = max(0.0, min(winH - 64.0, round(winH - vpH)))
                let cw = max(64.0, min(vpW, winW - cx))
                let ch = max(64.0, min(vpH, winH - cy))
                cropX = cx
                cropY = cy
                cropW = cw
                cropH = ch
                config.sourceRect = CGRect(x: cx, y: cy, width: cw, height: ch)
            } else if let cwOpt = self.opts.cropW, let chOpt = self.opts.cropH, cwOpt > 0, chOpt > 0 {
                let rawX = self.opts.cropX ?? 0
                let rawY = self.opts.cropY ?? 0
                let cx = max(0.0, min(rawX, max(0.0, winW - 64.0)))
                let cy = max(0.0, min(rawY, max(0.0, winH - 64.0)))
                let cw = max(64.0, min(cwOpt, winW - cx))
                let ch = max(64.0, min(chOpt, winH - cy))
                cropX = cx
                cropY = cy
                cropW = cw
                cropH = ch
                config.sourceRect = CGRect(x: cx, y: cy, width: cw, height: ch)
            }

            let scale = min(2.0, backingScale)
            let pixelW = max(64, Int(round(cropW * scale)) & ~1)
            let pixelH = max(64, Int(round(cropH * scale)) & ~1)

            config.width = pixelW
            config.height = pixelH
            config.scalesToFit = true
            config.preservesAspectRatio = true
            config.showsCursor = false
            config.ignoreShadowsSingleWindow = true
            config.shouldBeOpaque = true
            config.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(self.opts.fps))
            config.capturesAudio = false
            config.captureMicrophone = true
            config.microphoneCaptureDeviceID = audioDevice.uniqueID
            config.sampleRate = 44100
            config.channelCount = 2

            self.resolvedWindowTitle = targetWin.title ?? ""
            self.resolvedWindowApp = targetWin.owningApplication?.applicationName ?? ""
            self.resolvedAudioDevice = audioDevice.localizedName
            self.resolvedWidth = pixelW
            self.resolvedHeight = pixelH
            self.resolvedCropX = cropX
            self.resolvedCropY = cropY
            self.resolvedCropW = cropW
            self.resolvedCropH = cropH
            self.resolvedBackingScale = backingScale
            self.resolvedBrowserZoom = browserZoom

            let stream = SCStream(filter: filter, configuration: config, delegate: self)
            let recConfig = SCRecordingOutputConfiguration()
            recConfig.outputURL = outputURL
            recConfig.videoCodecType = .h264
            recConfig.outputFileType = .mp4

            let recOutput = SCRecordingOutput(configuration: recConfig, delegate: self)
            do {
                try stream.addRecordingOutput(recOutput)
            } catch {
                emitError(code: "recording_setup_failed", message: "Failed to configure recording output: \(error.localizedDescription)")
            }

            self.stream = stream
            self.recordingOutput = recOutput

            stream.startCapture { error in
                if let error = error {
                    emitError(code: "start_capture_failed", message: "Failed to start screen capture: \(error.localizedDescription)")
                }
            }
        }
    }

    func requestStop() {
        if isStopping || didFinish { return }
        isStopping = true

        let timeout = DispatchWorkItem { [weak self] in
            guard let self = self, !self.didFinish else { return }
            self.emitFinishedAndExit()
        }
        self.finishTimeoutWorkItem = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 6.0, execute: timeout)

        if let stream = stream, let recOutput = recordingOutput {
            try? stream.removeRecordingOutput(recOutput)
            stream.stopCapture { [weak self] _ in
                // Wait for recordingOutputDidFinishRecording if it hasn't fired yet.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    if let self = self, !self.didFinish {
                        // Delegate may still be flushing; timeout guards completion.
                    }
                }
            }
        } else {
            emitFinishedAndExit()
        }
    }

    func emitFinishedAndExit() {
        if didFinish { return }
        didFinish = true
        finishTimeoutWorkItem?.cancel()

        let durationSec: Double
        if let recOutput = recordingOutput {
            let secs = recOutput.recordedDuration.seconds
            durationSec = secs.isFinite && secs >= 0 ? secs : 0.0
        } else {
            durationSec = 0.0
        }

        var fileSize: Int64 = 0
        if let attrs = try? FileManager.default.attributesOfItem(atPath: opts.outputPath),
           let sz = attrs[.size] as? NSNumber {
            fileSize = sz.int64Value
        }

        emitJSON([
            "event": "finished",
            "outputPath": opts.outputPath,
            "durationSec": durationSec,
            "fileSize": fileSize,
            "width": resolvedWidth,
            "height": resolvedHeight,
            "audioDevice": resolvedAudioDevice,
        ])
        exit(0)
    }

    // MARK: - SCRecordingOutputDelegate

    func recordingOutputDidStartRecording(_ recordingOutput: SCRecordingOutput) {
        if didStart { return }
        didStart = true
        emitJSON([
            "event": "started",
            "outputPath": opts.outputPath,
            "windowTitle": resolvedWindowTitle,
            "windowApp": resolvedWindowApp,
            "audioDevice": resolvedAudioDevice,
            "width": resolvedWidth,
            "height": resolvedHeight,
            "cropX": resolvedCropX,
            "cropY": resolvedCropY,
            "cropW": resolvedCropW,
            "cropH": resolvedCropH,
            "backingScale": resolvedBackingScale,
            "browserZoom": resolvedBrowserZoom,
            "fps": opts.fps,
        ])
    }

    func recordingOutput(_ recordingOutput: SCRecordingOutput, didFailWithError error: Error) {
        finishTimeoutWorkItem?.cancel()
        emitError(code: "recording_failed", message: "Recording failed: \(error.localizedDescription)")
    }

    func recordingOutputDidFinishRecording(_ recordingOutput: SCRecordingOutput) {
        DispatchQueue.main.async { [weak self] in
            self?.emitFinishedAndExit()
        }
    }

    // MARK: - SCStreamDelegate

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        if isStopping || didFinish {
            return
        }
        emitError(code: "stream_stopped", message: "Capture stream stopped unexpectedly: \(error.localizedDescription)")
    }
}

// MARK: - Entry Point

_ = NSApplication.shared
let opts = parseOptions()

if opts.listDevices {
    let audioList = listAudioInputs().map { dev in
        [
            "name": dev.localizedName,
            "id": dev.uniqueID,
        ]
    }
    let hasScreen = CGPreflightScreenCaptureAccess()
    let micStatus = AVCaptureDevice.authorizationStatus(for: .audio)
    let micStatusStr: String
    switch micStatus {
    case .authorized: micStatusStr = "authorized"
    case .notDetermined: micStatusStr = "notDetermined"
    case .denied: micStatusStr = "denied"
    case .restricted: micStatusStr = "restricted"
    @unknown default: micStatusStr = "unknown"
    }

    if !hasScreen {
        emitJSON([
            "event": "devices",
            "screenPermission": false,
            "micPermission": micStatusStr,
            "audioInputs": audioList,
            "windows": [],
        ])
        exit(0)
    }

    SCShareableContent.getExcludingDesktopWindows(false, onScreenWindowsOnly: false) { content, error in
        if let error = error {
            emitError(code: "window_query_failed", message: error.localizedDescription)
        }
        let titleLower = opts.windowTitle.lowercased()
        let wins: [[String: Any]] = (content?.windows ?? []).compactMap { w in
            guard w.windowLayer == 0, w.frame.width >= 300, w.frame.height >= 200 else { return nil }
            let t = w.title ?? ""
            let appName = w.owningApplication?.applicationName ?? ""
            let bundleId = w.owningApplication?.bundleIdentifier ?? ""
            if !titleLower.isEmpty && !t.lowercased().contains(titleLower) && !BROWSER_BUNDLE_IDS.contains(bundleId) {
                return nil
            }
            return [
                "title": t,
                "app": appName,
                "bundleId": bundleId,
                "x": Double(w.frame.origin.x),
                "y": Double(w.frame.origin.y),
                "w": Double(w.frame.size.width),
                "h": Double(w.frame.size.height),
            ]
        }
        emitJSON([
            "event": "devices",
            "screenPermission": true,
            "micPermission": micStatusStr,
            "audioInputs": audioList,
            "windows": wins,
        ])
        exit(0)
    }
    RunLoop.main.run()
} else {
    guard #available(macOS 15.0, *) else {
        emitError(code: "unsupported_os", message: "Native MP4 recording requires macOS 15.0 or newer.")
    }
    ensureScreenPermission()
    let session = RecorderSession(opts: opts)
    ensureMicPermission { granted in
        guard granted else {
            emitError(
                code: "mic_permission",
                message: "Microphone / Audio Input permission is required to record from USB Audio CODEC. Open System Settings -> Privacy & Security -> Microphone, allow access for Cadenza/Terminal, then try again."
            )
        }
        DispatchQueue.main.async {
            session.start()
        }
    }
    RunLoop.main.run()
}
