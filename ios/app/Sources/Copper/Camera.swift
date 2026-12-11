@preconcurrency import AVFoundation
import JamiBridge
import SwiftUI

/// The camera in calls. libjami knows one camera, `camera`, in portrait BGRA pictures;
/// which of the iPhone's (front or back) feeds it is the app's choice. libjami starts and
/// stops it (StartCapture, StopCapture) and gets each picture through the bridge.
final class Camera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    static let shared = Camera()
    static let device = "camera"
    static let source = "camera://camera"
    static let width = 720, height = 1280, rate = 30

    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "copper.camera")
    private let output = AVCaptureVideoDataOutput()
    /// libjami's name for the camera it asked for; nil while stopped. On `queue`.
    private var feeding: String?
    private var front = true

    /// libjami asks (on its own threads).
    func capture(_ device: String, _ start: Bool) {
        queue.async {
            if start { self.start(device) } else { self.stop() }
        }
        Task { @MainActor in CameraState.shared.running = start }
    }

    /// The other camera (front ↔ back).
    func flip() {
        queue.async {
            self.front.toggle()
            if self.session.isRunning { self.configure() }
            let front = self.front
            Task { @MainActor in CameraState.shared.front = front }
        }
    }

    private func start(_ device: String) {
        feeding = device
        if !session.isRunning {
            configure()
            session.startRunning()
        }
    }

    private func stop() {
        feeding = nil
        if session.isRunning { session.stopRunning() }
    }

    private func configure() {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .hd1280x720
        for i in session.inputs { session.removeInput(i) }
        let position: AVCaptureDevice.Position = front ? .front : .back
        guard let cam = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position),
              let input = try? AVCaptureDeviceInput(device: cam), session.canAddInput(input) else { return }
        session.addInput(input)
        if session.outputs.isEmpty {
            output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            output.alwaysDiscardsLateVideoFrames = true
            output.setSampleBufferDelegate(self, queue: queue)
            if session.canAddOutput(output) { session.addOutput(output) }
        }
        // Portrait pictures, as the phone is held; the front camera's not mirrored (the
        // other side sees you as you are; only the preview is a mirror).
        if let c = output.connection(with: .video) {
            if c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }
            if c.isVideoMirroringSupported { c.automaticallyAdjustsVideoMirroring = false; c.isVideoMirrored = false }
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sample: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let device = feeding, let px = CMSampleBufferGetImageBuffer(sample) else { return }
        CVPixelBufferLockBaseAddress(px, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(px, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(px) else { return }
        _ = copper_ios_camera_frame(device, base.assumingMemoryBound(to: UInt8.self),
                                  CVPixelBufferGetBytesPerRow(px),
                                  Int32(CVPixelBufferGetWidth(px)), Int32(CVPixelBufferGetHeight(px)))
    }
}

/// What the call screen shows of the camera.
@MainActor @Observable final class CameraState {
    static let shared = CameraState()
    var running = false
    var front = true
}

/// Your camera, small in a corner of a video call (a mirror, like any front camera).
struct CameraPreview: UIViewRepresentable {
    final class View: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> View {
        let v = View()
        v.preview.session = Camera.shared.session
        v.preview.videoGravity = .resizeAspectFill
        return v
    }

    func updateUIView(_ v: View, context: Context) {}
}

/// The other side's video: libjami scales each picture into the shim's sink, and this
/// view copies the newest out on every screen refresh.
struct SinkView: UIViewRepresentable {
    let id: String

    final class View: UIView {
        var id = ""
        private var link: CADisplayLink?
        private var serial: UInt64 = 0
        private var buf = [UInt8](repeating: 0, count: 4 * 1280 * 720)

        override func didMoveToWindow() {
            super.didMoveToWindow()
            link?.invalidate()
            link = nil
            guard window != nil else { return }
            layer.contentsGravity = .resizeAspect
            let l = CADisplayLink(target: self, selector: #selector(tick))
            l.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
            l.add(to: .main, forMode: .common)
            link = l
        }

        @objc private func tick() {
            var w: Int32 = 0, h: Int32 = 0
            var r = buf.withUnsafeMutableBytes { copper_jami_sink_frame(id, &serial, $0.baseAddress, $0.count, &w, &h) }
            if r == -1 {
                buf = [UInt8](repeating: 0, count: Int(w) * Int(h) * 4)
                r = buf.withUnsafeMutableBytes { copper_jami_sink_frame(id, &serial, $0.baseAddress, $0.count, &w, &h) }
            }
            guard r == 1, w > 0, h > 0 else { return }
            let bytes = Int(w) * Int(h) * 4
            guard let data = CFDataCreate(nil, buf, bytes), let provider = CGDataProvider(data: data),
                  let image = CGImage(width: Int(w), height: Int(h), bitsPerComponent: 8, bitsPerPixel: 32,
                                      bytesPerRow: Int(w) * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue
                                          | CGBitmapInfo.byteOrder32Little.rawValue),
                                      provider: provider, decode: nil, shouldInterpolate: true,
                                      intent: .defaultIntent) else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layer.contents = image
            CATransaction.commit()
        }
    }

    func makeUIView(context: Context) -> View {
        let v = View()
        v.id = id
        return v
    }

    func updateUIView(_ v: View, context: Context) { v.id = id }
}
