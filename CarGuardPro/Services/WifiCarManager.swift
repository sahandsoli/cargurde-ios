import Foundation

final class WifiCarManager: ObservableObject {
    static let carBaseURL = "http://192.168.4.1"

    @Published private(set) var isConnected: Bool = false
    @Published private(set) var isReachableForPairing: Bool = false

    private var pollTask: Task<Void, Never>?
    private let session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 2.4
        cfg.timeoutIntervalForResource = 3.5
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: cfg)
    }()

    var phoneTokenProvider: () -> String = { "IOSDEFAULTTOKEN1" }
    var onConnectionChanged: ((Bool, String) -> Void)?
    var onMessageReceived: ((String) -> Void)?
    var onNeedWifiSettings: (() -> Void)?

    private func currentClockString() -> String {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "HH:mm:ss"
        return fmt.string(from: Date())
    }

    private func httpGet(_ pathAndQuery: String) async -> String? {
        guard let url = URL(string: "\(Self.carBaseURL)\(pathAndQuery)") else { return nil }
        do {
            let (data, resp) = try await session.data(from: url)
            guard (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            return String(data: data, encoding: .utf8)
        } catch {
            return nil
        }
    }

    func toggleConnect() {
        if isConnected || pollTask != nil {
            disconnect()
            return
        }

        onConnectionChanged?(false, "در حال اتصال و بررسی لایسنس وای‌فای خودرو...")
        Task { @MainActor in
            let tok = phoneTokenProvider().addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            let clk = currentClockString().addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            guard let initial = await httpGet("/status?t=\(tok)&clk=\(clk)")?.trimmingCharacters(in: .whitespacesAndNewlines) else {
                onConnectionChanged?(false, "آیفون به هات‌اسپات وای‌فای خودرو وصل نیست")
                onNeedWifiSettings?()
                return
            }

            if initial.contains("AUTH_ERR:UNPAIRED") {
                isReachableForPairing = true
                isConnected = false
                onConnectionChanged?(false, "برد پیدا شد — نیازمند وارد کردن کد لایسنس برد")
                onMessageReceived?("AUTH_ERR:UNPAIRED")
            } else if initial.contains("AUTH_ERR:LOCKED_OTHER_PHONE") {
                isReachableForPairing = false
                isConnected = false
                onConnectionChanged?(false, "دسترسی مسدود: برد با گوشی دیگری مچ شده است!")
                onMessageReceived?("AUTH_ERR:LOCKED_OTHER_PHONE")
            } else if initial.contains("CAR_DATA|") {
                isReachableForPairing = true
                isConnected = true
                let slots = await httpGet("/slots?t=\(tok)")
                onConnectionChanged?(true, "متصل به وای‌فای مستقیم خودرو (تایید لایسنس)")
                dispatchLines(initial)
                if let slots { dispatchLines(slots) }
                startPollingLoop()
            } else {
                onConnectionChanged?(false, "آیفون به هات‌اسپات وای‌فای خودرو وصل نیست")
                onNeedWifiSettings?()
            }
        }
    }

    func sendPairOverWifi(licenseCode: String) {
        Task { @MainActor in
            let tok = phoneTokenProvider()
            let tokEnc = tok.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            let pairRaw = "PAIR:\(licenseCode)|\(tok)"
            let pairEnc = pairRaw.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            if let resp = await httpGet("/cmd?t=\(tokEnc)&c=\(pairEnc)") {
                dispatchLines(resp)
                if resp.contains("AUTH_PAIRED_OK") {
                    isConnected = true
                    isReachableForPairing = true
                    onConnectionChanged?(true, "لایسنس تایید شد • متصل به وای‌فای خودرو")
                    startPollingLoop()
                }
            } else {
                onMessageReceived?("WIFI_NOT_REACHABLE")
            }
        }
    }

    func sendCommand(_ cmd: String) -> Bool {
        guard isConnected else { return false }
        Task { @MainActor in
            let tok = phoneTokenProvider().addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            let cmdEnc = cmd.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            if let resp = await httpGet("/cmd?t=\(tok)&c=\(cmdEnc)") {
                dispatchLines(resp)
            }
        }
        return true
    }

    private func startPollingLoop() {
        pollTask?.cancel()
        pollTask = Task { @MainActor in
            var failCount = 0
            while !Task.isCancelled && isConnected {
                let tok = phoneTokenProvider().addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
                let clk = currentClockString().addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
                if let body = await httpGet("/status?t=\(tok)&clk=\(clk)") {
                    if body.contains("AUTH_ERR:") {
                        isConnected = false
                        dispatchLines(body)
                        onConnectionChanged?(false, "قفل لایسنس فعال است")
                        break
                    }
                    failCount = 0
                    dispatchLines(body)
                } else {
                    failCount += 1
                }

                if failCount >= 4 {
                    isConnected = false
                    onConnectionChanged?(false, "اتصال وای‌فای خودرو قطع شد")
                    break
                }
                try? await Task.sleep(nanoseconds: 900_000_000)
            }
        }
    }

    @MainActor
    private func dispatchLines(_ multiLine: String) {
        for line in multiLine.components(separatedBy: .newlines) {
            let clean = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if !clean.isEmpty {
                onMessageReceived?(clean)
            }
        }
    }

    func disconnect() {
        pollTask?.cancel()
        pollTask = nil
        isConnected = false
        isReachableForPairing = false
        onConnectionChanged?(false, "وای‌فای خودرو قطع شد (کنترل پیامکی فعال است)")
    }
}
