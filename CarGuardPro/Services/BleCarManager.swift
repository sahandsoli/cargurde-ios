import Foundation
import CoreBluetooth

final class BleCarManager: NSObject, ObservableObject {
    static let serviceUUID = CBUUID(string: "6E400001-B5A3-F393-E0A9-E50E24DCCA9E")
    static let rxCharUUID  = CBUUID(string: "6E400002-B5A3-F393-E0A9-E50E24DCCA9E")
    static let txCharUUID  = CBUUID(string: "6E400003-B5A3-F393-E0A9-E50E24DCCA9E")
    static let deviceName  = "CarGuard-ESP32C3"

    @Published private(set) var isConnected: Bool = false
    @Published private(set) var isScanning: Bool = false

    private var centralManager: CBCentralManager?
    private var connectedPeripheral: CBPeripheral?
    private var rxCharacteristic: CBCharacteristic?
    private var scanTimeoutWorkItem: DispatchWorkItem?

    var phoneTokenProvider: () -> String = { "IOSDEFAULTTOKEN1" }
    var onConnectionChanged: ((Bool, String) -> Void)?
    var onMessageReceived: ((String) -> Void)?

    func prepareBluetoothPermission() {
        if centralManager == nil {
            centralManager = CBCentralManager(delegate: self, queue: .main)
        }
    }

    func toggleScanAndConnect() {
        prepareBluetoothPermission()
        guard let central = centralManager else { return }

        if isConnected {
            disconnect()
            return
        }
        guard central.state == .poweredOn else {
            onConnectionChanged?(false, "لطفاً بلوتوث آیفون را روشن کنید")
            return
        }
        if isScanning { return }

        isScanning = true
        onConnectionChanged?(false, "در حال جستجوی بلوتوث خودرو (\(Self.deviceName))...")
        central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])

        scanTimeoutWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, self.isScanning else { return }
            self.stopScan()
            if !self.isConnected {
                self.onConnectionChanged?(false, "بلوتوث خودرو پیدا نشد (کنترل پیامکی و آنلاین فعال است)")
            }
        }
        scanTimeoutWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 12.0, execute: work)
    }

    private func stopScan() {
        isScanning = false
        scanTimeoutWorkItem?.cancel()
        centralManager?.stopScan()
    }

    func disconnect() {
        stopScan()
        if let peripheral = connectedPeripheral {
            centralManager?.cancelPeripheralConnection(peripheral)
        }
        connectedPeripheral = nil
        rxCharacteristic = nil
        isConnected = false
        onConnectionChanged?(false, "بلوتوث قطع شد (کنترل پیامکی و آنلاین فعال است)")
    }

    @discardableResult
    func sendCommand(_ cmd: String) -> Bool {
        guard isConnected,
              let peripheral = connectedPeripheral,
              let rx = rxCharacteristic else { return false }

        let payload: String
        if cmd.uppercased().hasPrefix("PAIR:") || cmd.hasPrefix("AUTH:") {
            payload = cmd
        } else {
            payload = "AUTH:\(phoneTokenProvider())|\(cmd)"
        }

        guard let data = payload.data(using: .utf8) else { return false }
        let writeType: CBCharacteristicWriteType = rx.properties.contains(.write) ? .withResponse : .withoutResponse
        peripheral.writeValue(data, for: rx, type: writeType)
        return true
    }
}

extension BleCarManager: CBCentralManagerDelegate, CBPeripheralDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state != .poweredOn && isConnected {
            isConnected = false
            onConnectionChanged?(false, "بلوتوث آیفون خاموش است")
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let advName = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name ?? ""
        let uuids = (advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID]) ?? []
        if advName == Self.deviceName || uuids.contains(Self.serviceUUID) {
            stopScan()
            connectedPeripheral = peripheral
            peripheral.delegate = self
            onConnectionChanged?(false, "در حال اتصال به بلوتوث خودرو...")
            central.connect(peripheral, options: nil)
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([Self.serviceUUID])
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        isConnected = false
        rxCharacteristic = nil
        connectedPeripheral = nil
        onConnectionChanged?(false, "ارتباط بلوتوث با خودرو قطع شد")
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let services = peripheral.services else { return }
        for service in services where service.uuid == Self.serviceUUID {
            peripheral.discoverCharacteristics([Self.rxCharUUID, Self.txCharUUID], for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard let chars = service.characteristics else { return }
        for ch in chars {
            if ch.uuid == Self.rxCharUUID {
                rxCharacteristic = ch
            } else if ch.uuid == Self.txCharUUID {
                peripheral.setNotifyValue(true, for: ch)
            }
        }
        isConnected = true
        onConnectionChanged?(true, "متصل به بلوتوث خودرو (\(Self.deviceName))")

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
            self?.sendCommand("CMD:STATUS")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.95) { [weak self] in
            let fmt = DateFormatter()
            fmt.locale = Locale(identifier: "en_US_POSIX")
            fmt.dateFormat = "HH:mm:ss"
            self?.sendCommand("CMD:TIME:\(fmt.string(from: Date()))")
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard characteristic.uuid == Self.txCharUUID,
              let data = characteristic.value,
              let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else { return }
        DispatchQueue.main.async { [weak self] in
            self?.onMessageReceived?(text)
        }
    }
}
