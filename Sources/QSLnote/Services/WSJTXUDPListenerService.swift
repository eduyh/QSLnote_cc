import Foundation
import Darwin
import Observation
import QSLnoteCore

/// Background BSD UDP socket holder whose deinit cleanly cancels and closes the socket
/// without touching MainActor state.
private final class UDPSocketHolder: @unchecked Sendable {
    private var source: DispatchSourceRead?
    private let queue = DispatchQueue(label: "io.github.eduyh.QSLnote.wsjtx-udp", qos: .utility)

    func start(port: Int, bindAllInterfaces: Bool, onPacket: @escaping @Sendable (Data) -> Void) throws {
        stop()

        let fd = Darwin.socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
        guard fd >= 0 else {
            throw NSError(
                domain: NSPOSIXErrorDomain,
                code: Int(errno),
                userInfo: [NSLocalizedDescriptionKey: "UDPソケット作成に失敗しました (\(String(cString: strerror(errno))))"]
            )
        }

        var yes: Int32 = 1
        _ = Darwin.setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))
        _ = Darwin.setsockopt(fd, SOL_SOCKET, SO_REUSEPORT, &yes, socklen_t(MemoryLayout<Int32>.size))

        let flags = Darwin.fcntl(fd, F_GETFL, 0)
        if flags >= 0 {
            _ = Darwin.fcntl(fd, F_SETFL, flags | O_NONBLOCK)
        }

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = UInt16(port).bigEndian
        if bindAllInterfaces {
            addr.sin_addr = in_addr(s_addr: INADDR_ANY.bigEndian)
        } else {
            addr.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))
        }

        let bindResult = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                Darwin.bind(fd, sockPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bindResult == 0 else {
            let errCode = errno
            Darwin.close(fd)
            throw NSError(
                domain: NSPOSIXErrorDomain,
                code: Int(errCode),
                userInfo: [NSLocalizedDescriptionKey: "UDPポート \(port) の待機に失敗しました (\(String(cString: strerror(errCode))))"]
            )
        }

        let readSource = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
        readSource.setEventHandler {
            var buffer = [UInt8](repeating: 0, count: 65536)
            while true {
                let received = Darwin.recvfrom(fd, &buffer, buffer.count, 0, nil, nil)
                if received > 0 {
                    onPacket(Data(buffer[0..<received]))
                } else {
                    break
                }
            }
        }
        readSource.setCancelHandler {
            Darwin.close(fd)
        }
        self.source = readSource
        readSource.resume()
    }

    func stop() {
        source?.cancel()
        source = nil
    }

    deinit {
        stop()
    }
}

@MainActor
@Observable
public final class WSJTXUDPListenerService {
    public private(set) var isListening: Bool = false
    public private(set) var listeningPort: Int = 2237
    public private(set) var bindingAllInterfaces: Bool = false
    public private(set) var lastClientName: String?
    public private(set) var lastPacketAt: Date?
    public private(set) var latestStatus: WSJTXStatusInfo?
    public private(set) var receivedQSOCount: Int = 0
    public private(set) var lastLoggedSummary: String?
    public var lastError: String?

    public var onReceiveDatagram: (@MainActor (Data) -> Void)?

    private let socketHolder = UDPSocketHolder()

    public init() {}

    public func start(port: Int, bindAllInterfaces: Bool) {
        let clampedPort = max(1024, min(65535, port))
        if isListening && listeningPort == clampedPort && bindingAllInterfaces == bindAllInterfaces {
            return
        }

        lastError = nil
        do {
            try socketHolder.start(port: clampedPort, bindAllInterfaces: bindAllInterfaces) { [weak self] data in
                Task { @MainActor [weak self] in
                    self?.handleRawDatagram(data)
                }
            }
            listeningPort = clampedPort
            bindingAllInterfaces = bindAllInterfaces
            isListening = true
        } catch {
            isListening = false
            lastError = error.localizedDescription
        }
    }

    public func stop() {
        socketHolder.stop()
        isListening = false
    }

    public func updateObservedStatus(clientName: String?, status: WSJTXStatusInfo?) {
        lastPacketAt = Date()
        if let clientName, !clientName.isEmpty {
            lastClientName = clientName
        }
        if let status {
            latestStatus = status
        }
    }

    public func recordLoggedQSO(summary: String) {
        receivedQSOCount += 1
        lastLoggedSummary = summary
        lastPacketAt = Date()
    }

    private func handleRawDatagram(_ data: Data) {
        lastPacketAt = Date()
        onReceiveDatagram?(data)
    }
}
