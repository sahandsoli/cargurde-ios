import Foundation
import SwiftUI
import CoreLocation
import LocalAuthentication
import UserNotifications
import AudioToolbox
import UIKit

@MainActor
final class CarGuardViewModel: NSObject, ObservableObject {

    // MARK: - مدیران ارتباط مستقیم وای‌فای و بلوتوث
    let bleManager = BleCarManager()
    let wifiManager = WifiCarManager()

    // MARK: - وضعیت قفل ورود به اپلیکیشن (Face ID / Touch ID + رمز)
    @Published var isAppUnlocked: Bool = false
    @Published var selectedTab: Int = 0

    // MARK: - تنظیمات دائمی ذخیره شده در آیفون
    @AppStorage("app_lock_pin") var savedAppPin: String = "1234"
    @AppStorage("phone_biometric_enabled") var phoneBiometricEnabled: Bool = true
    @AppStorage("saved_board_license") var savedBoardLicense: String = ""
    @AppStorage("board_paired_confirmed") var boardPairedConfirmed: Bool = false
    @AppStorage("car_wifi_ssid") var carWifiSsid: String = "CarGuard-WiFi"
    @AppStorage("car_wifi_pass") var carWifiPass: String = "12345678"
    @AppStorage("owner_phone") var ownerPhone: String = ""
    @AppStorage("car_phone") var carSimPhone: String = ""
    @AppStorage("live_topic") var liveTopic: String = "sahand_car_tracker_c3"
    @AppStorage("car_apn") var carApn: String = "mtnirancell"
    @AppStorage("auto_sms_fallback") var autoSmsFallback: Bool = true
    @AppStorage("anti_theft_enabled") var antiTheftEnabled: Bool = true
    @AppStorage("occupied_slots_csv") private var occupiedSlotsCsv: String = ""

    // MARK: - وضعیت لحظه‌ای تله‌متری خودرو، باتری بکاپ و نقشه
    @Published var connectionSubtitle: String = "آماده اتصال (وای‌فای / بلوتوث / پیامک)"
    @Published var isDirectWifiConnected: Bool = false
    @Published var isDirectBleConnected: Bool = false

    @Published var carPowerOn: Bool = false
    @Published var remoteLocked: Bool = false
    @Published var speedKmh: Double = 0.0
    @Published var satellites: Int = 0
    @Published var hasFix: Bool = false
    @Published var carCoordinate = CLLocationCoordinate2D(latitude: 35.6892, longitude: 51.3890)
    @Published var gpsDetailsText: String = "آخرین بروزرسانی موقعیت: در انتظار سیگنال خودرو..."

    // وضعیت باتری بکاپ گوشه هدر و هشدار قطع باتری اصلی خودرو
    @Published var onBackupBattery: Bool = false
    @Published var backupBatteryPercent: Int = -1
    @Published var backupBatteryVolts: Double = 0.0
    @Published var batteryCutTime: String = ""
    @Published var showBatteryCutEmergencyAlert: Bool = false

    // مسیریابی زنده داخل اپ (OSRM + فالبک آفلاین قطب‌نما)
    @Published var inAppNavActive: Bool = false
    @Published var userCoordinate: CLLocationCoordinate2D?
    @Published var routePolyline: [CLLocationCoordinate2D] = []
    @Published var routeDistanceText: String = ""
    @Published var routeEtaText: String = ""
    @Published var isOfflineDirectRoute: Bool = false
    @Published var smsLiveTrackingActive: Bool = false

    // جایگاه‌های ۱۰گانه اثر انگشت
    @Published var occupiedFingerSlots: Set<Int> = []
    @Published var enrollDialogVisible: Bool = false
    @Published var enrollSlotTitle: String = ""
    @Published var enrollStepMessage: String = ""

    // دیالوگ‌ها و اعلان‌ها
    @Published var toastMessage: String?
    @Published var showLicensePromptSheet: Bool = false
    @Published var showLockedOtherPhoneAlert: Bool = false
    @Published var showWifiSettingsAlert: Bool = false
    @Published var showBackupDetailsSheet: Bool = false
    @Published var showManualCoordsSheet: Bool = false
    @Published var pendingSmsBody: String?

    private let locationManager = CLLocationManager()
    private var gprsStreamTask: Task<Void, Never>?
    private var activeStreamTopic: String = ""
    private var lastGprsPacketDate: Date = .distantPast
    private var lastAnnouncedCutSignature: String = ""

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest

        loadSavedState()
        bindManagers()
        requestStartupPermissions()
        restartLiveGprsStream()
    }

    // MARK: - توکن سخت‌افزاری یکتای آیفون برای قفل لایسنس برد
    func getOrCreatePhoneHardwareToken() -> String {
        let key = "phone_hw_token_ios"
        if let existing = UserDefaults.standard.string(forKey: key), existing.count >= 12 {
            return existing
        }
        let vendor = UIDevice.current.identifierForVendor?.uuidString.replacingOccurrences(of: "-", with: "").uppercased() ?? ""
        let rand = UUID().uuidString.replacingOccurrences(of: "-", with: "").uppercased()
        let token = String((vendor + rand).prefix(16)).padding(toLength: 16, withPad: "A", startingAt: 0)
        UserDefaults.standard.set(token, forKey: key)
        return token
    }

    private func loadSavedState() {
        let savedLat = UserDefaults.standard.double(forKey: "last_lat")
        let savedLng = UserDefaults.standard.double(forKey: "last_lng")
        if abs(savedLat) > 0.0001 || abs(savedLng) > 0.0001 {
            carCoordinate = CLLocationCoordinate2D(latitude: savedLat, longitude: savedLng)
            hasFix = true
        }
        let savedPct = UserDefaults.standard.object(forKey: "last_bkp_pct") as? Int ?? -1
        backupBatteryPercent = savedPct
        backupBatteryVolts = UserDefaults.standard.double(forKey: "last_bkp_volts")
        onBackupBattery = UserDefaults.standard.bool(forKey: "last_on_bkp_bat")
        batteryCutTime = UserDefaults.standard.string(forKey: "last_bat_cut_time") ?? ""

        occupiedFingerSlots = Set(
            occupiedSlotsCsv.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
        )
    }

    private func bindManagers() {
        wifiManager.phoneTokenProvider = { [weak self] in
            self?.getOrCreatePhoneHardwareToken() ?? "IOSDEFAULTTOKEN1"
        }
        wifiManager.onConnectionChanged = { [weak self] connected, statusText in
            guard let self else { return }
            self.isDirectWifiConnected = connected
            self.connectionSubtitle = statusText
        }
        wifiManager.onMessageReceived = { [weak self] msg in
            self?.handleIncomingCarMessage(msg, sourceLabel: "وای‌فای مستقیم")
        }
        wifiManager.onNeedWifiSettings = { [weak self] in
            self?.showWifiSettingsAlert = true
        }

        bleManager.phoneTokenProvider = { [weak self] in
            self?.getOrCreatePhoneHardwareToken() ?? "IOSDEFAULTTOKEN1"
        }
        bleManager.onConnectionChanged = { [weak self] connected, statusText in
            guard let self else { return }
            self.isDirectBleConnected = connected
            if !self.isDirectWifiConnected {
                self.connectionSubtitle = statusText
            }
        }
        bleManager.onMessageReceived = { [weak self] msg in
            self?.handleIncomingCarMessage(msg, sourceLabel: "بلوتوث مستقیم")
        }
    }

    // MARK: - درخواست خودکار تمامی دسترسی‌های لازم هنگام اولین اجرا
    func requestStartupPermissions() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        locationManager.requestWhenInUseAuthorization()
        bleManager.prepareBluetoothPermission()

        if phoneBiometricEnabled && !isAppUnlocked {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
                guard let self, !self.isAppUnlocked else { return }
                self.unlockWithBiometric()
            }
        }
    }

    // MARK: - باز کردن قفل اپ با Face ID / Touch ID یا رمز
    func unlockWithPin(_ entered: String) {
        if TelemetryParser.normalizeDigits(entered.trimmingCharacters(in: .whitespaces)) == savedAppPin {
            withAnimation(.spring(response: 0.38, dampingFraction: 0.8)) {
                isAppUnlocked = true
            }
        } else {
            showToast("رمز عبور وارد شده اشتباه است!")
        }
    }

    func unlockWithBiometric() {
        let ctx = LAContext()
        var err: NSError?
        if ctx.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &err) {
            ctx.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: "ورود امن به محافظ هوشمند خودرو") { success, _ in
                if success {
                    DispatchQueue.main.async {
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.8)) {
                            self.isAppUnlocked = true
                        }
                    }
                }
            }
        } else {
            showToast("Face ID / Touch ID روی این دستگاه فعال نیست؛ با رمز عبور وارد شوید")
        }
    }

    // MARK: - ارسال دستورات خودرو (وای‌فای -> بلوتوث -> پیامک)
    var isDirectConnected: Bool { isDirectWifiConnected || isDirectBleConnected }

    @discardableResult
    func sendLocalDirectCommand(_ cmd: String) -> Bool {
        if isDirectWifiConnected && wifiManager.sendCommand(cmd) {
            return true
        }
        if isDirectBleConnected && bleManager.sendCommand(cmd) {
            return true
        }
        return false
    }

    func sendCarCommand(directCmd: String, smsFallbackCode: String, successNote: String) {
        if sendLocalDirectCommand(directCmd) {
            showToast(successNote)
        } else {
            triggerSmsCommand(smsFallbackCode)
        }
    }

    func triggerSmsCommand(_ code: String) {
        let target = TelemetryParser.normalizeDigits(carSimPhone).trimmingCharacters(in: .whitespaces)
        guard target.count >= 7 else {
            selectedTab = 2
            showToast("ابتدا در تب تنظیمات، شماره سیم‌کارت داخل خودرو را ذخیره کنید")
            return
        }
        pendingSmsBody = code
        let encodedBody = code.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? code
        if let url = URL(string: "sms:\(target)&body=\(encodedBody)") {
            UIApplication.shared.open(url)
        }
    }

    // MARK: - لایسنس اختصاصی برد
    func submitBoardLicensePairing(_ code: String) {
        let clean = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard clean.count >= 6 else {
            showToast("کد لایسنس وارد شده معتبر نیست")
            return
        }
        savedBoardLicense = clean
        let tok = getOrCreatePhoneHardwareToken()
        if isDirectBleConnected {
            bleManager.sendCommand("PAIR:\(clean)|\(tok)")
            showToast("در حال ثبت لایسنس و قفل انحصاری برد از طریق بلوتوث...")
        } else {
            wifiManager.sendPairOverWifi(licenseCode: clean)
            showToast("در حال ثبت لایسنس و قفل انحصاری برد از طریق وای‌فای...")
        }
    }

    func unpairBoardLicense() {
        if !sendLocalDirectCommand("CMD:UNPAIR") {
            showToast("برای آزادسازی مچ، ابتدا با وای‌فای یا بلوتوث همین گوشی به برد متصل شوید")
        }
    }

    // MARK: - پردازش پیام‌های دریافتی از برد (وای‌فای / بلوتوث / اینترنت GPRS / پیامک کپی‌شده)
    func handleIncomingCarMessage(_ raw: String, sourceLabel: String) {
        if raw.contains("AUTH_ERR:UNPAIRED") {
            boardPairedConfirmed = false
            showLicensePromptSheet = true
            return
        }
        if raw.contains("AUTH_ERR:LOCKED_OTHER_PHONE") {
            wifiManager.disconnect()
            bleManager.disconnect()
            showLockedOtherPhoneAlert = true
            return
        }
        if raw.contains("AUTH_ERR:BAD_LICENSE") {
            showToast("خطا: کد لایسنس وارد شده اشتباه است!")
            showLicensePromptSheet = true
            return
        }
        if raw.contains("AUTH_PAIRED_OK") {
            showLicensePromptSheet = false
            boardPairedConfirmed = true
            showToast("تبریک! لایسنس تایید شد و برد انحصاراً روی همین آیفون قفل گردید.")
        }
        if raw.contains("AUTH_UNPAIRED_OK") || raw.contains("UNPAIR_OK") {
            boardPairedConfirmed = false
            wifiManager.disconnect()
            bleManager.disconnect()
            showToast("قفل مچ برد آزاد شد.")
            return
        }
        if raw.contains("WIFI_NOT_REACHABLE") {
            showToast("ارتباط با برد برقرار نشد؛ ابتدا وای‌فای یا بلوتوث خودرو را وصل کنید")
            return
        }

        if sourceLabel == "اینترنت زنده GPRS" {
            lastGprsPacketDate = Date()
        }

        let batAlert = TelemetryParser.parseBatteryAlert(raw)
        let telemetry = TelemetryParser.parseTelemetry(raw)

        if let alert = batAlert {
            let pct = alert.backupPercent >= 0 ? alert.backupPercent : (telemetry?.backupBatteryPercent ?? backupBatteryPercent)
            let volts = alert.backupVolts > 0.1 ? alert.backupVolts : (telemetry?.backupBatteryVolts ?? backupBatteryVolts)
            let cTime = !alert.timeStr.isEmpty ? alert.timeStr : (telemetry?.batteryCutTime ?? currentTimeString())
            applyBackupBatteryState(onBackup: alert.isCut, cutTime: cTime, percent: pct, volts: volts, forceAlert: alert.isCut)
        }

        if let t = telemetry {
            if batAlert == nil {
                let cTime = (t.batteryCutTime?.isEmpty == false ? t.batteryCutTime! : (batteryCutTime.isEmpty ? currentTimeString() : batteryCutTime))
                applyBackupBatteryState(onBackup: t.onBackupBattery, cutTime: cTime, percent: t.backupBatteryPercent, volts: t.backupBatteryVolts, forceAlert: false)
            }

            carPowerOn = t.powerOn
            remoteLocked = t.remoteLocked
            antiTheftEnabled = t.antiTheftEnabled
            speedKmh = t.speedKmh
            satellites = t.satellites

            if sourceLabel.contains("وای‌فای") || sourceLabel.contains("بلوتوث") {
                boardPairedConfirmed = true
            }
            if let ssid = t.wifiSsid, !ssid.isEmpty {
                carWifiSsid = ssid
            }

            let validCoords = abs(t.lat) > 0.0001 || abs(t.lng) > 0.0001
            let nowStr = currentTimeString()
            if validCoords {
                hasFix = true
                carCoordinate = CLLocationCoordinate2D(latitude: t.lat, longitude: t.lng)
                UserDefaults.standard.set(t.lat, forKey: "last_lat")
                UserDefaults.standard.set(t.lng, forKey: "last_lng")
                gpsDetailsText = String(format: "بروزرسانی %@ (%@) • مختصات: %.5f , %.5f", nowStr, sourceLabel, t.lat, t.lng)
                if inAppNavActive {
                    Task { await refreshInAppRoute() }
                }
            } else {
                gpsDetailsText = "بروزرسانی \(nowStr) (\(sourceLabel)) • جستجوی ماهواره GPS (\(t.satellites))"
            }
        }

        if let slots = TelemetryParser.parseOccupiedSlots(raw) {
            occupiedFingerSlots = slots
            saveOccupiedSlots()
        }

        if raw.hasPrefix("FP_STEP:") {
            let step = String(raw.dropFirst("FP_STEP:".count))
            if step.hasPrefix("PLACE_1") {
                enrollStepMessage = "مرحله ۱ از ۲:\nانگشت خود را روی سنسور اثر انگشت قرار دهید..."
            } else if step.hasPrefix("REMOVE") {
                enrollStepMessage = "عالی! تصویر اول ثبت شد.\nاکنون انگشت را از روی سنسور بردارید..."
            } else if step.hasPrefix("PLACE_2") {
                enrollStepMessage = "مرحله ۲ از ۲:\nهمان انگشت را مجدداً روی سنسور قرار دهید..."
            } else if step.hasPrefix("SUCCESS:"), let id = Int(step.replacingOccurrences(of: "SUCCESS:", with: "")) {
                occupiedFingerSlots.insert(id)
                saveOccupiedSlots()
                enrollStepMessage = "✅ اثر انگشت شماره \(id) با موفقیت در سنسور خودرو ذخیره شد!"
            } else if step.contains("MISMATCH") {
                enrollStepMessage = "خطا: دو بار لمس انگشت مطابقت نداشت. مجدداً تلاش کنید."
            } else if step.contains("TIMEOUT") {
                enrollStepMessage = "زمان ثبت به پایان رسید (تایم‌اوت)."
            } else {
                enrollStepMessage = "وضعیت سنسور: \(step)"
            }
        }

        if raw.hasPrefix("FP_ENROLL_OK|"), let id = Int(raw.replacingOccurrences(of: "FP_ENROLL_OK|", with: "").trimmingCharacters(in: .whitespaces)) {
            occupiedFingerSlots.insert(id)
            saveOccupiedSlots()
            showToast("اثر انگشت جایگاه \(id) ثبت شد!")
        }

        if raw.hasPrefix("FP_DELETED:") || raw.hasPrefix("FP_DELETED|") {
            let digits = raw.filter(\.isNumber)
            if let id = Int(digits) {
                occupiedFingerSlots.remove(id)
                saveOccupiedSlots()
                showToast("اثر انگشت جایگاه \(id) حذف شد")
            }
        }

        if raw == "FP_CLEARED" {
            occupiedFingerSlots.removeAll()
            saveOccupiedSlots()
            showToast("تمامی اثر انگشت‌ها پاک شدند")
        }
    }

    private func applyBackupBatteryState(onBackup: Bool, cutTime: String, percent: Int, volts: Double, forceAlert: Bool) {
        let wasOnBackup = onBackupBattery
        onBackupBattery = onBackup
        if percent >= 0 {
            backupBatteryPercent = min(100, max(0, percent))
            UserDefaults.standard.set(backupBatteryPercent, forKey: "last_bkp_pct")
        }
        if volts > 0.1 {
            backupBatteryVolts = volts
            UserDefaults.standard.set(volts, forKey: "last_bkp_volts")
        }
        if !cutTime.isEmpty {
            batteryCutTime = cutTime
            UserDefaults.standard.set(cutTime, forKey: "last_bat_cut_time")
        }
        UserDefaults.standard.set(onBackup, forKey: "last_on_bkp_bat")

        if onBackup {
            let sig = "CUT|\(batteryCutTime)"
            if forceAlert || !wasOnBackup || sig != lastAnnouncedCutSignature {
                lastAnnouncedCutSignature = sig
                AudioServicesPlayAlertSound(kSystemSoundID_Vibrate)
                postCriticalLocalNotification(cutTime: batteryCutTime, pct: backupBatteryPercent)
                showBatteryCutEmergencyAlert = true
            }
        } else if wasOnBackup {
            lastAnnouncedCutSignature = ""
            showBatteryCutEmergencyAlert = false
            showToast("برق باتری اصلی خودرو مجدداً وصل شد")
        }
    }

    private func postCriticalLocalNotification(cutTime: String, pct: Int) {
        let content = UNMutableNotificationContent()
        content.title = "🚨 هشدار فوری سرقت: باتری اصلی خودرو قطع شد!"
        let pctTxt = pct >= 0 ? "\(pct)%" : "فعال"
        content.body = "ساعت قطع: \(cutTime) • شارژ باتری بکاپ: \(pctTxt)"
        content.sound = .defaultCritical
        let req = UNNotificationRequest(identifier: "bat_cut_\(UUID().uuidString)", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req)
    }

    // MARK: - مدیریت جایگاه‌های اثر انگشت
    func slotCustomName(_ slotId: Int) -> String {
        UserDefaults.standard.string(forKey: "fp_name_\(slotId)") ?? "جایگاه شماره \(slotId)"
    }

    func renameSlot(_ slotId: Int, newName: String) {
        let clean = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        UserDefaults.standard.set(clean.isEmpty ? "جایگاه شماره \(slotId)" : clean, forKey: "fp_name_\(slotId)")
        objectWillChange.send()
    }

    func startEnroll(slotId: Int) {
        let title = slotCustomName(slotId)
        if isDirectConnected {
            enrollSlotTitle = title
            enrollStepMessage = "در حال آماده‌سازی سنسور اثر انگشت برای \(title)...\nمنتظر بوق سنسور بمانید و انگشت را قرار دهید."
            enrollDialogVisible = true
            sendLocalDirectCommand("ENROLL:\(slotId)")
        } else {
            triggerSmsCommand("E\(slotId)")
        }
    }

    func deleteSlot(_ slotId: Int) {
        if !sendLocalDirectCommand("DELETE:\(slotId)") {
            triggerSmsCommand("DEL\(slotId)")
        }
    }

    private func saveOccupiedSlots() {
        occupiedSlotsCsv = occupiedFingerSlots.sorted().map(String.init).joined(separator: ",")
    }

    // MARK: - استریم زنده اینترنتی GPRS (ntfy.sh)
    func restartLiveGprsStream() {
        let topic = liveTopic.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !topic.isEmpty else { return }
        if gprsStreamTask != nil && activeStreamTopic == topic { return }

        gprsStreamTask?.cancel()
        activeStreamTopic = topic
        gprsStreamTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let url = URL(string: "https://ntfy.sh/\(topic)/json") else { break }
                do {
                    let (bytes, _) = try await URLSession.shared.bytes(from: url)
                    for try await line in bytes.lines {
                        if Task.isCancelled { break }
                        guard line.hasPrefix("{"),
                              let data = line.data(using: .utf8),
                              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                              (obj["event"] as? String) == "message",
                              let msg = obj["message"] as? String,
                              !msg.isEmpty else { continue }
                        await MainActor.run {
                            self?.handleIncomingCarMessage(msg, sourceLabel: "اینترنت زنده GPRS")
                        }
                    }
                } catch {
                    try? await Task.sleep(nanoseconds: 5_000_000_000)
                }
            }
        }
    }

    // MARK: - مسیریابی زنده داخل اپ (OSRM + فالبک آفلاین)
    func toggleInAppLiveNavigation() {
        if inAppNavActive {
            stopInAppNavigation()
        } else {
            guard hasFix else {
                showManualCoordsSheet = true
                showToast("ابتدا مختصات خودرو را دریافت یا وارد کنید")
                return
            }
            inAppNavActive = true
            locationManager.requestWhenInUseAuthorization()
            locationManager.startUpdatingLocation()
            Task { await refreshInAppRoute() }
        }
    }

    func stopInAppNavigation() {
        inAppNavActive = false
        locationManager.stopUpdatingLocation()
        routePolyline = []
        routeDistanceText = ""
        routeEtaText = ""
    }

    func applyManualCoordinatesInput(_ raw: String, startRoute: Bool) {
        guard let parsed = TelemetryParser.parseTelemetry(raw),
              (abs(parsed.lat) > 0.0001 || abs(parsed.lng) > 0.0001) else {
            showToast("فرمت مختصات یا پیامک وارد شده معتبر نیست")
            return
        }
        handleIncomingCarMessage(raw, sourceLabel: "ورود مختصات / پیامک")
        if startRoute && !inAppNavActive {
            toggleInAppLiveNavigation()
        }
    }

    func refreshInAppRoute() async {
        guard inAppNavActive, hasFix, let u = userCoordinate else { return }
        let urlStr = String(
            format: "https://router.project-osrm.org/route/v1/driving/%.6f,%.6f;%.6f,%.6f?overview=full&geometries=geojson",
            u.longitude, u.latitude, carCoordinate.longitude, carCoordinate.latitude
        )
        if let url = URL(string: urlStr),
           let (data, resp) = try? await URLSession.shared.data(from: url),
           (resp as? HTTPURLResponse)?.statusCode == 200,
           let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let routes = root["routes"] as? [[String: Any]],
           let r0 = routes.first,
           let geom = r0["geometry"] as? [String: Any],
           let coords = geom["coordinates"] as? [[Double]] {

            let dist = r0["distance"] as? Double ?? 0.0
            let dur = r0["duration"] as? Double ?? 0.0
            let pts = coords.compactMap { pair -> CLLocationCoordinate2D? in
                guard pair.count >= 2 else { return nil }
                return CLLocationCoordinate2D(latitude: pair[1], longitude: pair[0])
            }
            if pts.count >= 2 {
                routePolyline = pts
                isOfflineDirectRoute = false
                routeDistanceText = formatDistancePersian(dist)
                let mins = max(1, Int(round(dur / 60.0)))
                routeEtaText = "حدود \(mins) دقیقه با خودرو"
                return
            }
        }

        // فالبک آفلاین بدون اینترنت
        let uLoc = CLLocation(latitude: u.latitude, longitude: u.longitude)
        let cLoc = CLLocation(latitude: carCoordinate.latitude, longitude: carCoordinate.longitude)
        let dist = uLoc.distance(from: cLoc)
        routePolyline = [u, carCoordinate]
        isOfflineDirectRoute = true
        routeDistanceText = formatDistancePersian(dist)
        routeEtaText = "خط مستقیم آفلاین"
    }

    func openInExternalMaps() {
        guard hasFix else {
            showToast("هنوز مختصات معتبر GPS دریافت نشده است")
            return
        }
        let lat = carCoordinate.latitude
        let lng = carCoordinate.longitude
        if let url = URL(string: "http://maps.apple.com/?daddr=\(lat),\(lng)&dirflg=d") {
            UIApplication.shared.open(url)
        }
    }

    private func formatDistancePersian(_ meters: Double) -> String {
        meters < 1000 ? "\(Int(meters)) متر" : String(format: "%.2f کیلومتر", meters / 1000.0)
    }

    private func currentTimeString() -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm:ss"
        return fmt.string(from: Date())
    }

    func showToast(_ msg: String) {
        withAnimation(.spring()) { toastMessage = msg }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) { [weak self] in
            if self?.toastMessage == msg {
                withAnimation { self?.toastMessage = nil }
            }
        }
    }
}

extension CarGuardViewModel: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        Task { @MainActor in
            self.userCoordinate = last.coordinate
            if self.inAppNavActive {
                await self.refreshInAppRoute()
            }
        }
    }
}
