
import Foundation
import UIKit
import Flutter
import Network
import CoreMotion

/// Batches coalesced and predicted touches and streams them over an EventChannel.
@objc public class TouchStream: NSObject, FlutterStreamHandler {
    private var eventSink: FlutterEventSink?
    private weak var view: UIView?
    private var recognizer: TouchCaptureRecognizer?
    private var fileHandle: FileHandle?
    private var imuFileHandle: FileHandle?
    private var iCloudFileHandle: FileHandle?
    private var iCloudImuFileHandle: FileHandle?
    private var connection: NWConnection?
    private var connectionHandler: ConnectionStatusHandler?
    private var participantId: Int?
    private var currentFileName: String?
    private var latestMotion: CMDeviceMotion?
    private let motionManager = CMMotionManager()
    private let motionQueue: OperationQueue = {
        let q = OperationQueue()
        q.maxConcurrentOperationCount = 1
        return q
    }()
    private var imuSwipeId: Int = -1
    public var currentSwipeId: Int { recognizer?.lastAssignedId ?? 0 }

    public static func attach(to controller: FlutterViewController) {
        let stream = TouchStream()
        stream.view = controller.view

        let channel = FlutterEventChannel(name: "com.dominikschoen.touch_stream", binaryMessenger: controller.binaryMessenger)
        channel.setStreamHandler(stream)

        let method = FlutterMethodChannel(name: "com.dominikschoen.touch_stream/method", binaryMessenger: controller.binaryMessenger)
        method.setMethodCallHandler { call, result in
            switch call.method {
            case "startRecording":
                guard let args = call.arguments as? [String: Any], let name = args["fileName"] as? String else {
                    result(FlutterError(code: "ARG_ERROR", message: "fileName required", details: nil))
                    return
                }
                if let pid = args["participantId"] as? Int {
                    stream.participantId = pid
                }
                do {
                    let path = try stream.startRecording(fileName: name)
                    result(path)
                } catch {
                    result(FlutterError(code: "IO_ERROR", message: error.localizedDescription, details: nil))
                }
            case "stopRecording":
                stream.stopRecording()
                result(nil)
            case "currentSwipeId":
                result(stream.currentSwipeId)
            case "setServer":
                guard let args = call.arguments as? [String: Any],
                      let host = args["host"] as? String,
                      let port = args["port"] as? Int else {
                    result(FlutterError(code: "ARG_ERROR", message: "host and port required", details: nil))
                    return
                }
                if let pid = args["participantId"] as? Int {
                    stream.participantId = pid
                }
                stream.setServer(host: host, port: port)
                result(nil)
            default:
                result(FlutterMethodNotImplemented)
            }
        }

        let connHandler = ConnectionStatusHandler()
        let connChannel = FlutterEventChannel(name: "com.dominikschoen.touch_stream/connection", binaryMessenger: controller.binaryMessenger)
        connChannel.setStreamHandler(connHandler)
        stream.connectionHandler = connHandler

        // Add recognizer that does NOT cancel touches so Flutter still receives gestures normally.
        let recog = TouchCaptureRecognizer(sendBatch: { batch in
            stream.handleBatch(batch)
        }, swipeEvent: { id, began in
            stream.notifySwipe(id: id, began: began)
        })
        recog.cancelsTouchesInView = false
        recog.delaysTouchesBegan = false
        recog.delaysTouchesEnded = false
        controller.view.addGestureRecognizer(recog)
        stream.recognizer = recog
    }

    public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        self.eventSink = events
        return nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        self.eventSink = nil
        return nil
    }

    private func startRecording(fileName: String) throws -> String {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let url = docs.appendingPathComponent(fileName)
        let header = "participantId\tswipeId\tt_us\tx\ty\tphase\tforce\tnorm\tcoalesced\tpredicted\tax\tay\taz\tgx\tgy\tgz\n"
        FileManager.default.createFile(atPath: url.path, contents: header.data(using: .utf8), attributes: nil)
        fileHandle = try FileHandle(forWritingTo: url)
        fileHandle?.seekToEndOfFile()
        // Prepare IMU logging file with matching name and start updates
        let baseName = url.deletingPathExtension().lastPathComponent
        let imuName = baseName + "_imu.tsv"
        let imuUrl = docs.appendingPathComponent(imuName)
        let imuHeader = "participantId\tswipeId\tt_us\tax\tay\taz\tgx\tgy\tgz\n"
        FileManager.default.createFile(atPath: imuUrl.path, contents: imuHeader.data(using: .utf8), attributes: nil)
        imuFileHandle = try FileHandle(forWritingTo: imuUrl)
        imuFileHandle?.seekToEndOfFile()

        if let ubiq = FileManager.default.url(forUbiquityContainerIdentifier: nil)?.appendingPathComponent("Documents") {
            let cloudUrl = ubiq.appendingPathComponent(fileName)
            FileManager.default.createFile(atPath: cloudUrl.path, contents: header.data(using: .utf8), attributes: nil)
            iCloudFileHandle = try? FileHandle(forWritingTo: cloudUrl)
            iCloudFileHandle?.seekToEndOfFile()

            let cloudImuUrl = ubiq.appendingPathComponent(imuName)
            FileManager.default.createFile(atPath: cloudImuUrl.path, contents: imuHeader.data(using: .utf8), attributes: nil)
            iCloudImuFileHandle = try? FileHandle(forWritingTo: cloudImuUrl)
            iCloudImuFileHandle?.seekToEndOfFile()
        } else {
            iCloudFileHandle = nil
            iCloudImuFileHandle = nil
        }

        startIMUUpdates()

        let name = url.lastPathComponent
        currentFileName = name
        sendToServer("recording,started,\(name)\n")
        return url.path
    }

    private func stopRecording() {
        if #available(iOS 13.0, *) {
            try? fileHandle?.close()
            try? iCloudFileHandle?.close()
        } else {
            fileHandle?.closeFile()
            iCloudFileHandle?.closeFile()
        }
        fileHandle = nil
        iCloudFileHandle = nil
        stopIMUUpdates()
        if let name = currentFileName {
            sendToServer("recording,ended,\(name)\n")
        } else {
            sendToServer("recording,ended\n")
        }
        currentFileName = nil
    }

    private func handleBatch(_ batch: [Any]) {
        eventSink?(batch)
        for case let dict as [String: Any] in batch {
            if let line = tsvLine(from: dict), let data = line.data(using: .utf8) {
                fileHandle?.write(data)
                iCloudFileHandle?.write(data)
            }
        }
    }

    private func tsvLine(from dict: [String: Any]) -> String? {
        guard let t = dict["t_us"] as? Int,
              let x = dict["x"] as? Double,
              let y = dict["y"] as? Double,
              let phase = dict["phase"] as? String,
              let force = dict["force"] as? Double,
              let norm = dict["norm"] as? Double,
              let coalesced = dict["coalesced"] as? Bool,
              let predicted = dict["predicted"] as? Bool,
              let id = dict["id"] as? Int else { return nil }
        let pid = participantId ?? 0
        let motion = latestMotion
        let ax = motion?.userAcceleration.x ?? 0
        let ay = motion?.userAcceleration.y ?? 0
        let az = motion?.userAcceleration.z ?? 0
        let gx = motion?.rotationRate.x ?? 0
        let gy = motion?.rotationRate.y ?? 0
        let gz = motion?.rotationRate.z ?? 0
        return String(
            format: "%d\t%d\t%lld\t%.5f\t%.5f\t%@\t%.5f\t%.5f\t%d\t%d\t%.6f\t%.6f\t%.6f\t%.6f\t%.6f\t%.6f\n",
            locale: Locale(identifier: "en_US_POSIX"),
            pid, id, t, x, y, phase, force, norm, coalesced ? 1 : 0, predicted ? 1 : 0,
            ax, ay, az, gx, gy, gz
        )
    }

    private func setServer(host: String, port: Int) {
        connection?.cancel()
        let nwHost = NWEndpoint.Host(host)
        guard let nwPort = NWEndpoint.Port(rawValue: UInt16(port)) else {
            connectionHandler?.send(status: "invalid")
            return
        }
        let conn = NWConnection(host: nwHost, port: nwPort, using: .tcp)
        connection = conn
        connectionHandler?.send(status: "connecting")
        conn.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:
                self?.connectionHandler?.send(status: "connected")
            case .failed(_):
                self?.connectionHandler?.send(status: "failed")
            case .waiting(_):
                self?.connectionHandler?.send(status: "waiting")
            case .cancelled:
                self?.connectionHandler?.send(status: "cancelled")
            default:
                break
            }
        }
        conn.start(queue: DispatchQueue.global())
    }

    private func notifySwipe(id: Int, began: Bool) {
        imuSwipeId = began ? id : -1
        let phase = began ? "began" : "ended"
        sendToServer("\(id),\(phase)\n")
    }

    private func startIMUUpdates() {
        guard motionManager.isDeviceMotionAvailable else { return }
        imuSwipeId = -1
        motionManager.deviceMotionUpdateInterval = 1.0 / 100.0
        motionManager.startDeviceMotionUpdates(to: motionQueue) { [weak self] motion, error in
            guard let self = self, let motion = motion else { return }
            self.latestMotion = motion
            let pid = self.participantId ?? 0
            let swipe = self.imuSwipeId
            let ts = Int(Date().timeIntervalSince1970 * 1_000_000)
            let a = motion.userAcceleration
            let g = motion.rotationRate
            let line = String(
                format: "%d\t%d\t%lld\t%.6f\t%.6f\t%.6f\t%.6f\t%.6f\t%.6f\n",
                locale: Locale(identifier: "en_US_POSIX"),
                pid, swipe, ts,
                a.x, a.y, a.z,
                g.x, g.y, g.z
            )
            if let data = line.data(using: .utf8) {
                self.imuFileHandle?.write(data)
                self.iCloudImuFileHandle?.write(data)
            }
        }
    }

    private func stopIMUUpdates() {
        motionManager.stopDeviceMotionUpdates()
        motionQueue.waitUntilAllOperationsAreFinished()
        if #available(iOS 13.0, *) {
            try? imuFileHandle?.close()
            try? iCloudImuFileHandle?.close()
        } else {
            imuFileHandle?.closeFile()
            iCloudImuFileHandle?.closeFile()
        }
        imuFileHandle = nil
        iCloudImuFileHandle = nil
        latestMotion = nil
    }

    private func sendToServer(_ message: String) {
        guard let conn = connection else { return }
        let final: String
        if let pid = participantId {
            final = "\(pid),\(message)"
        } else {
            final = message
        }
        let data = final.data(using: .utf8) ?? Data()
        conn.send(content: data, completion: .contentProcessed { _ in })
    }
}

fileprivate class ConnectionStatusHandler: NSObject, FlutterStreamHandler {
    private var sink: FlutterEventSink?

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        sink = events
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        sink = nil
        return nil
    }

    func send(status: String) {
        sink?(status)
    }
}

/// Custom recognizer to forward high-fidelity touch data.
fileprivate class TouchCaptureRecognizer: UIGestureRecognizer {
    private let sendBatch: ([Any]) -> Void
    private let swipeEvent: (Int, Bool) -> Void
    private var nextId: Int = 1
    private var touchIds: [UITouch: Int] = [:]
    private(set) var lastAssignedId: Int = 0
    init(sendBatch: @escaping ([Any]) -> Void, swipeEvent: @escaping (Int, Bool) -> Void) {
        self.sendBatch = sendBatch
        self.swipeEvent = swipeEvent
        super.init(target: nil, action: nil)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        for t in touches {
            if touchIds[t] == nil {
                touchIds[t] = nextId
                swipeEvent(nextId, true)
                lastAssignedId = nextId
                nextId += 1
            }
        }
        state = .began
        send(touches, event: event, phase: "began")
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        state = .changed
        send(touches, event: event, phase: "moved")
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        state = .ended
        send(touches, event: event, phase: "ended")
        for t in touches {
            if let id = touchIds[t] {
                swipeEvent(id, false)
                touchIds.removeValue(forKey: t)
            }
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        state = .cancelled
        send(touches, event: event, phase: "cancelled")
        for t in touches {
            if let id = touchIds[t] {
                swipeEvent(id, false)
                touchIds.removeValue(forKey: t)
            }
        }
    }

    private func send(_ touches: Set<UITouch>, event: UIEvent, phase: String) {
        guard let view = self.view else { return }
        var out: [Any] = []
        let nowUs = Int(Date().timeIntervalSince1970 * 1_000_000)

        for touch in touches {
            // Coalesced touches since the last event
            let coalesced = event.coalescedTouches(for: touch) ?? []
            for t in coalesced {
                let id = touchIds[touch] ?? 0
                out.append(self.sampleDict(t, in: view, phase: phase, coalesced: true, predicted: false, fallbackTs: nowUs, id: id))
            }
            // The actual touch
            let id = touchIds[touch] ?? 0
            out.append(self.sampleDict(touch, in: view, phase: phase, coalesced: false, predicted: false, fallbackTs: nowUs, id: id))

            // Predicted touches (optional, useful for drawing)
            let predicted = event.predictedTouches(for: touch) ?? []
            for t in predicted {
                let id = touchIds[touch] ?? 0
                out.append(self.sampleDict(t, in: view, phase: phase, coalesced: false, predicted: true, fallbackTs: nowUs, id: id))
            }
        }
        if !out.isEmpty {
            sendBatch(out)
        }
    }

    private func sampleDict(_ t: UITouch, in view: UIView, phase: String, coalesced: Bool, predicted: Bool, fallbackTs: Int, id: Int) -> [String: Any] {
        let loc = t.location(in: view)
        let maxF = t.maximumPossibleForce
        let f = t.force
        let norm = maxF > 0 ? f / maxF : 0
        // t.timestamp is seconds since system boot; convert to absolute epoch (approx):
        let tsUs = fallbackTs // simpler & consistent across samples in this batch
        return [
            "id": id,
            "t_us": tsUs,
            "x": Double(loc.x),
            "y": Double(loc.y),
            "phase": phase,
            "force": Double(f),
            "norm": Double(norm),
            "coalesced": coalesced,
            "predicted": predicted
        ]
    }
}
