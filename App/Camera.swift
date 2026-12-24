import AVFoundation
import SwiftUI

/// A small camera: front and back, flash, one photo at a time.
@MainActor @Observable
final class Camera: NSObject {
    /// `asking`: iOS has never asked, so the page that explains it comes first.
    enum Status { case unknown, asking, ready, refused, missing }

    private(set) var status = Status.unknown
    private(set) var isFront = false
    var flash = false
    @ObservationIgnored let session = AVCaptureSession()
    @ObservationIgnored private let output = AVCapturePhotoOutput()
    @ObservationIgnored private let queue = DispatchQueue(label: "camera")
    @ObservationIgnored private var waiting: CheckedContinuation<Data?, Never>?

    func start() async {
        #if DEBUG
        if DemoCloud.scene == "cameraOff" { status = .refused; return }
        if DemoCloud.scene == "cameraNew", status == .unknown { status = .asking; return }
        #endif
        guard AVCaptureDevice.default(for: .video) != nil else { status = .missing; return }
        if status == .unknown, AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined { status = .asking; return }
        guard await AVCaptureDevice.requestAccess(for: .video) else { status = .refused; return }
        configure()
        let session = session
        queue.async { if !session.isRunning { session.startRunning() } }
        status = .ready
    }

    func stop() {
        let session = session
        queue.async { if session.isRunning { session.stopRunning() } }
    }

    func flip() {
        isFront.toggle()
        configure()
    }

    private func configure() {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .photo
        session.inputs.forEach(session.removeInput)
        let side: AVCaptureDevice.Position = isFront ? .front : .back
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: side) ?? AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else { return }
        session.addInput(input)
        if session.outputs.isEmpty, session.canAddOutput(output) { session.addOutput(output) }
        if let connection = output.connection(with: .video), connection.isVideoMirroringSupported {
            // Selfies are saved the way people saw themselves on screen.
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = isFront
        }
    }

    func take(angle: CGFloat) async -> Data? {
        guard status == .ready, waiting == nil, let connection = output.connection(with: .video), connection.isActive else { return nil }
        if connection.isVideoRotationAngleSupported(angle) { connection.videoRotationAngle = angle }
        let settings = AVCapturePhotoSettings()
        if output.supportedFlashModes.contains(.on) { settings.flashMode = flash ? .on : .off }
        return await withCheckedContinuation { continuation in
            waiting = continuation
            output.capturePhoto(with: settings, delegate: self)
        }
    }

    private func finish(_ data: Data?) {
        waiting?.resume(returning: data)
        waiting = nil
    }
}

extension Camera: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: (any Error)?) {
        let data = error == nil ? photo.fileDataRepresentation() : nil
        Task { @MainActor in self.finish(data) }
    }
}

struct CameraPreview: UIViewRepresentable {
    let camera: Camera
    /// Reports the angle that keeps photos upright, including on an iPad held sideways.
    var onAngle: (CGFloat) -> Void

    final class Preview: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
        var onAngle: (CGFloat) -> Void = { _ in }

        override func layoutSubviews() {
            super.layoutSubviews()
            turn()
        }

        func turn() {
            guard let input = previewLayer.session?.inputs.first as? AVCaptureDeviceInput else { return }
            let coordinator = AVCaptureDevice.RotationCoordinator(device: input.device, previewLayer: previewLayer)
            let angle = coordinator.videoRotationAngleForHorizonLevelPreview
            if let connection = previewLayer.connection, connection.isVideoRotationAngleSupported(angle) { connection.videoRotationAngle = angle }
            onAngle(angle)
        }
    }

    func makeUIView(context: Context) -> Preview {
        let view = Preview()
        view.previewLayer.session = camera.session
        view.previewLayer.videoGravity = .resizeAspectFill
        view.onAngle = onAngle
        return view
    }

    func updateUIView(_ view: Preview, context: Context) {
        _ = camera.isFront
        view.turn()
    }
}
