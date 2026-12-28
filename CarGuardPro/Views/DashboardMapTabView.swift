import SwiftUI
import MapKit

struct DashboardMapTabView: View {
    @EnvironmentObject var vm: CarGuardViewModel
    @State private var showKillConfirm = false
    @State private var cameraRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 35.6892, longitude: 51.3890),
        span: MKCoordinateSpan(latitudeDelta: 0.015, longitudeDelta: 0.015)
    )

    var body: some View {
        VStack(spacing: 8) {
            antiTheftMasterCard
            telemetryGaugesRow
            powerActionButtons
            liveMapCard
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
        .onChange(of: vm.carCoordinate.latitude) { _ in
            withAnimation(.easeInOut(duration: 0.45)) {
                cameraRegion.center = vm.carCoordinate
            }
        }
        .alert("خاموش کردن و قطع برق خودرو", isPresented: $showKillConfirm) {
            Button("بله، خاموش کن", role: .destructive) {
                vm.sendCarCommand(directCmd: "CMD:OFF", smsFallbackCode: "1", successNote: "فرمان قطع برق خودرو اجرا شد!")
            }
            Button("انصراف", role: .cancel) {}
        } message: {
            Text("آیا از خاموش کردن خودرو و قطع کامل رله برق مطمئن هستید؟")
        }
    }

    // ۱. کارت کلید اصلی سیستم ضد سرقت
    private var antiTheftMasterCard: some View {
        HStack(spacing: 11) {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.86))
                    .frame(width: 38, height: 38)
                Image(systemName: vm.antiTheftEnabled ? "shield.lefthalf.filled.badge.checkmark" : "shield.slash.fill")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundColor(vm.antiTheftEnabled ? LiquidPalette.skyPrimary : LiquidPalette.amberGold)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(vm.antiTheftEnabled ? "سیستم ضد سرقت: فعال" : "سیستم ضد سرقت: غیرفعال (آزاد)")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundColor(vm.antiTheftEnabled ? LiquidPalette.textPrimary : LiquidPalette.amberGold)

                Text(vm.antiTheftEnabled ? "محافظت با اثر انگشت روشن است" : "بدون نیاز به اثر انگشت • رله برق خودرو دائم روشن است")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(LiquidPalette.textSecondary)
                    .lineLimit(1)
            }

            Spacer()

            Toggle("", isOn: Binding(
                get: { vm.antiTheftEnabled },
                set: { enabled in
                    vm.antiTheftEnabled = enabled
                    if enabled {
                        vm.sendCarCommand(directCmd: "ANTITHEFT:ON", smsFallbackCode: "LOCK", successNote: "سیستم ضد سرقت فعال شد")
                    } else {
                        vm.sendCarCommand(directCmd: "ANTITHEFT:OFF", smsFallbackCode: "3", successNote: "ضد سرقت غیرفعال شد (برق دائم روشن)")
                    }
                }
            ))
            .labelsHidden()
            .tint(LiquidPalette.skyBright)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .liquidGlassCard(
            cornerRadius: 20,
            tintStroke: vm.antiTheftEnabled ? LiquidPalette.skyBright : LiquidPalette.amberGold
        )
    }

    // ۲. ردیف ۳ نشانگر وضعیت خودرو
    private var telemetryGaugesRow: some View {
        HStack(spacing: 7) {
            let statusTuple: (String, Color) = !vm.antiTheftEnabled
                ? ("دائم روشن (آزاد)", LiquidPalette.amberGold)
                : (vm.carPowerOn ? ("روشن (برق وصل)", LiquidPalette.emeraldOn) :
                   (vm.remoteLocked ? ("قطع برق (قفل)", LiquidPalette.crimsonOff) : ("آماده فرمان", LiquidPalette.amberGold)))

            gaugeTile(title: "وضعیت رله برق", value: statusTuple.0, valueColor: statusTuple.1)
            gaugeTile(title: "سرعت خودرو", value: String(format: "%.1f km/h", vm.speedKmh), valueColor: LiquidPalette.skyPrimary)
            gaugeTile(title: "ماهواره GPS", value: "\(vm.satellites) فعال", valueColor: LiquidPalette.textPrimary)
        }
    }

    private func gaugeTile(title: String, value: String, valueColor: Color) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(LiquidPalette.textMuted)
            Text(value)
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundColor(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .liquidGlassCard(cornerRadius: 16, fillOpacity: 0.72)
    }

    // ۳. دکمه‌های روشن کردن و خاموش کردن خودرو (بدون عدد ۱ و ۲)
    private var powerActionButtons: some View {
        HStack(spacing: 8) {
            Button {
                vm.sendCarCommand(directCmd: "CMD:ON", smsFallbackCode: "2", successNote: "برق خودرو وصل و روشن شد")
            } label: {
                Label("روشن کردن خودرو", systemImage: "power")
            }
            .buttonStyle(LiquidGlassFilledButtonStyle(
                topColor: Color(red: 0.06, green: 0.73, blue: 0.51),
                bottomColor: LiquidPalette.emeraldOn,
                height: 50
            ))

            Button {
                showKillConfirm = true
            } label: {
                Label("خاموش کردن خودرو", systemImage: "bolt.slash.fill")
            }
            .buttonStyle(LiquidGlassFilledButtonStyle(
                topColor: Color(red: 0.96, green: 0.25, blue: 0.37),
                bottomColor: LiquidPalette.crimsonOff,
                height: 50
            ))
        }
    }

    // ۴. کارت شیشه مایع نقشه زنده و مسیریاب لحظه‌ای داخل اپ
    private var liveMapCard: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topTrailing) {
                CarRouteMapRepresentable(
                    carCoordinate: vm.carCoordinate,
                    userCoordinate: vm.userCoordinate,
                    routePolyline: vm.routePolyline,
                    isOfflineRoute: vm.isOfflineDirectRoute,
                    powerOn: vm.carPowerOn,
                    antiTheftOn: vm.antiTheftEnabled
                )
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                // HUD شیشه‌ای روی نقشه
                VStack(alignment: .leading, spacing: 2) {
                    let st = !vm.antiTheftEnabled ? "ضدسرقت خاموش (آزاد)" : (vm.carPowerOn ? "روشن (برق وصل)" : "خاموش (برق قطع)")
                    Text("وضعیت: \(st)")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(LiquidPalette.textPrimary)
                    Text(String(format: "%.5f , %.5f", vm.carCoordinate.latitude, vm.carCoordinate.longitude))
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundColor(LiquidPalette.skyPrimary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .liquidGlassCard(cornerRadius: 13, fillOpacity: 0.80)
                .padding(8)

                if vm.inAppNavActive && !vm.routeDistanceText.isEmpty {
                    VStack {
                        Spacer()
                        HStack {
                            Text("🧭 فاصله: \(vm.routeDistanceText) • \(vm.routeEtaText)")
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .foregroundColor(LiquidPalette.textPrimary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .liquidGlassCard(cornerRadius: 14, tintStroke: LiquidPalette.skyBright, fillOpacity: 0.88)
                            Spacer()
                        }
                        .padding(8)
                    }
                }
            }
            .frame(maxHeight: .infinity)

            VStack(alignment: .leading, spacing: 6) {
                Text(vm.gpsDetailsText)
                    .font(.system(size: 10.8, weight: .bold))
                    .foregroundColor(LiquidPalette.textSecondary)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Button("مکان‌یابی فوری") {
                        vm.sendCarCommand(directCmd: "CMD:STATUS", smsFallbackCode: "GPS", successNote: "موقعیت لحظه‌ای درخواست شد")
                    }
                    .buttonStyle(LiquidGlassOutlinedButtonStyle(height: 37))

                    Button(vm.smsLiveTrackingActive ? "تعقیب زنده: روشن" : "تعقیب زنده: خاموش") {
                        vm.smsLiveTrackingActive.toggle()
                        if vm.smsLiveTrackingActive {
                            vm.triggerSmsCommand("TRACK:35")
                        } else {
                            vm.triggerSmsCommand("TRACK OFF")
                        }
                    }
                    .buttonStyle(LiquidGlassOutlinedButtonStyle(
                        strokeColor: LiquidPalette.emeraldOn,
                        textColor: LiquidPalette.emeraldOn,
                        height: 37
                    ))
                }

                HStack(spacing: 6) {
                    Button(vm.inAppNavActive ? "توقف مسیریابی زنده" : "مسیریابی زنده داخل اپ") {
                        vm.toggleInAppLiveNavigation()
                    }
                    .buttonStyle(LiquidGlassFilledButtonStyle(
                        topColor: vm.inAppNavActive ? LiquidPalette.crimsonOff : LiquidPalette.skyIce,
                        bottomColor: vm.inAppNavActive ? LiquidPalette.crimsonOff : LiquidPalette.skyPrimary,
                        height: 39
                    ))

                    Button("از روی مختصات") {
                        vm.showManualCoordsSheet = true
                    }
                    .buttonStyle(LiquidGlassOutlinedButtonStyle(height: 39))
                    .frame(width: 105)

                    Button("مپ") {
                        vm.openInExternalMaps()
                    }
                    .buttonStyle(LiquidGlassOutlinedButtonStyle(
                        strokeColor: LiquidPalette.textMuted,
                        textColor: LiquidPalette.textSecondary,
                        height: 39
                    ))
                    .frame(width: 56)
                }
            }
            .padding(10)
        }
        .liquidGlassCard(cornerRadius: 22)
    }
}

// MARK: - نقشه MapKit با رسم خط مسیر زنده (UIViewRepresentable برای سازگاری کامل با iOS 16+)
struct CarRouteMapRepresentable: UIViewRepresentable {
    var carCoordinate: CLLocationCoordinate2D
    var userCoordinate: CLLocationCoordinate2D?
    var routePolyline: [CLLocationCoordinate2D]
    var isOfflineRoute: Bool
    var powerOn: Bool
    var antiTheftOn: Bool

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.showsCompass = true
        map.showsUserLocation = true
        let region = MKCoordinateRegion(
            center: carCoordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.014, longitudeDelta: 0.014)
        )
        map.setRegion(region, animated: false)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.isOfflineRoute = isOfflineRoute

        map.removeAnnotations(map.annotations.filter { !($0 is MKUserLocation) })
        let carAnn = MKPointAnnotation()
        carAnn.coordinate = carCoordinate
        carAnn.title = "خودروی من"
        map.addAnnotation(carAnn)

        map.removeOverlays(map.overlays)
        if routePolyline.count >= 2 {
            let poly = MKPolyline(coordinates: routePolyline, count: routePolyline.count)
            map.addOverlay(poly)
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var isOfflineRoute = false

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            guard let poly = overlay as? MKPolyline else { return MKOverlayRenderer(overlay: overlay) }
            let r = MKPolylineRenderer(polyline: poly)
            r.strokeColor = isOfflineRoute
                ? UIColor(red: 0.85, green: 0.47, blue: 0.02, alpha: 0.95)
                : UIColor(red: 0.01, green: 0.52, blue: 0.78, alpha: 0.95)
            r.lineWidth = 5
            if isOfflineRoute { r.lineDashPattern = [8, 6] }
            return r
        }
    }
}
