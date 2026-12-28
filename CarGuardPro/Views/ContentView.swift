import SwiftUI

struct ContentView: View {
    @EnvironmentObject var vm: CarGuardViewModel
    @State private var licenseInputText: String = ""
    @State private var manualCoordsText: String = ""

    var body: some View {
        ZStack {
            // ۱. بوم پس‌زمینه زنده شیشه مایع آبی روشن
            LiquidGlassMeshBackground()

            // ۲. داشبورد اصلی ۳ تب
            VStack(spacing: 8) {
                headerBar
                    .padding(.horizontal, 12)
                    .padding(.top, 4)

                segmentedTabBar
                    .padding(.horizontal, 12)

                if vm.onBackupBattery {
                    batteryCutEmergencyBanner
                        .padding(.horizontal, 12)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                Group {
                    switch vm.selectedTab {
                    case 0:
                        DashboardMapTabView()
                    case 1:
                        FingerprintsTabView()
                    default:
                        SettingsSecurityTabView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            // ۳. صفحه قفل امنیتی شیشه مایع هنگام ورود
            if !vm.isAppUnlocked {
                LockScreenView()
                    .transition(.opacity)
                    .zIndex(20)
            }

            // ۴. کپسول اعلان شناور (Liquid Toast)
            if let toast = vm.toastMessage {
                VStack {
                    Spacer()
                    Text(toast)
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundColor(LiquidPalette.textPrimary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .liquidGlassCard(cornerRadius: 18, tintStroke: LiquidPalette.skyBright, fillOpacity: 0.85)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 18)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(30)
            }
        }
        // دیالوگ هشدار فوری سرقت و قطع باتری اصلی خودرو
        .alert("🚨 هشدار فوری سرقت: باتری اصلی خودرو قطع شد!", isPresented: $vm.showBatteryCutEmergencyAlert) {
            Button("قطع فوری برق موتور خودرو", role: .destructive) {
                vm.sendCarCommand(directCmd: "CMD:OFF", smsFallbackCode: "1", successNote: "برق خودرو قطع شد!")
            }
            Button("متوجه شدم", role: .cancel) {}
        } message: {
            let pctTxt = vm.backupBatteryPercent >= 0 ? "\(vm.backupBatteryPercent)%" : "فعال"
            Text("باتری ۱۲ ولت خودرو در ساعت \(vm.batteryCutTime) قطع شد و سیستم روی باتری بکاپ (\(pctTxt)) فعال است.")
        }
        // دیالوگ مسدود بودن دسترسی روی گوشی غیرمجاز
        .alert("دسترسی غیرمجاز مسدود شد!", isPresented: $vm.showLockedOtherPhoneAlert) {
            Button("متوجه شدم", role: .cancel) {}
        } message: {
            Text("این برد دارای لایسنس فعال است و انحصاراً با گوشی صاحب اصلی خودرو مچ و قفل شده است.")
        }
        // راهنمای اتصال به هات‌اسپات وای‌فای خودرو
        .alert("اتصال به وای‌فای خودرو", isPresented: $vm.showWifiSettingsAlert) {
            Button("تنظیمات وای‌فای آیفون") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button("بستن", role: .cancel) {}
        } message: {
            Text("ابتدا در لیست وای‌فای آیفون به شبکه «\(vm.carWifiSsid)» متصل شوید (آی‌پی: 192.168.4.1) و سپس دکمه وای‌فای را بزنید.")
        }
        // شیت جزئیات باتری بکاپ گوشه هدر
        .sheet(isPresented: $vm.showBackupDetailsSheet) {
            backupBatteryDetailSheet
                .presentationDetents([.height(270)])
                .environment(\.layoutDirection, .rightToLeft)
        }
        // شیت فعال‌سازی لایسنس برد
        .sheet(isPresented: $vm.showLicensePromptSheet) {
            licensePromptSheet
                .presentationDetents([.height(300)])
                .environment(\.layoutDirection, .rightToLeft)
        }
        // شیت لرن زنده اثر انگشت
        .sheet(isPresented: $vm.enrollDialogVisible) {
            liveEnrollSheet
                .presentationDetents([.height(270)])
                .environment(\.layoutDirection, .rightToLeft)
        }
        // شیت ورود دستی مختصات یا پیامک
        .sheet(isPresented: $vm.showManualCoordsSheet) {
            manualCoordsSheet
                .presentationDetents([.height(330)])
                .environment(\.layoutDirection, .rightToLeft)
        }
    }

    // MARK: - هدر شیشه مایع آبی روشن با نشانگر دائمی شارژ باتری بکاپ
    private var headerBar: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.95), LiquidPalette.skyIce.opacity(0.35)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 46, height: 46)
                    .overlay(Circle().stroke(LiquidPalette.skyBright.opacity(0.6), lineWidth: 1.4))

                Image(systemName: "car.circle.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 34, height: 34)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [LiquidPalette.skyBright, LiquidPalette.skyPrimary],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("محافظ هوشمند خودرو")
                    .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                    .foregroundColor(LiquidPalette.textPrimary)
                    .lineLimit(1)

                Text("● \(vm.connectionSubtitle)")
                    .font(.system(size: 10.8, weight: .bold, design: .rounded))
                    .foregroundColor(vm.isDirectConnected ? LiquidPalette.emeraldOn : LiquidPalette.skyPrimary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            VStack(alignment: .trailing, spacing: 5) {
                // نشانگر دائمی گوشه هدر: درصد شارژ باتری بکاپ
                Button {
                    vm.showBackupDetailsSheet = true
                } label: {
                    let pctStr = vm.backupBatteryPercent >= 0 ? "\(vm.backupBatteryPercent)%" : "--٪"
                    let label = vm.onBackupBattery
                        ? (vm.backupBatteryPercent >= 0 ? "🚨 بکاپ: \(pctStr)" : "🚨 روی بکاپ")
                        : "🔋 بکاپ: \(pctStr)"
                    let badgeColor: Color = vm.onBackupBattery
                        ? LiquidPalette.crimsonOff
                        : (vm.backupBatteryPercent >= 40 ? LiquidPalette.emeraldOn :
                           (vm.backupBatteryPercent >= 20 ? LiquidPalette.amberGold :
                            (vm.backupBatteryPercent >= 0 ? LiquidPalette.crimsonOff : LiquidPalette.skyPrimary)))

                    Text(label)
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundColor(badgeColor)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3.5)
                        .background(
                            Capsule()
                                .fill(vm.onBackupBattery ? Color(red: 1.0, green: 0.90, blue: 0.92) : Color.white.opacity(0.88))
                        )
                        .overlay(
                            Capsule().strokeBorder(badgeColor.opacity(0.75), lineWidth: 1.2)
                        )
                }

                HStack(spacing: 5) {
                    Button {
                        vm.wifiManager.toggleConnect()
                    } label: {
                        Label(vm.isDirectWifiConnected ? "قطع وای‌فای" : "وای‌فای", systemImage: "wifi")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .foregroundColor(LiquidPalette.emeraldOn)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.84)))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(LiquidPalette.emeraldOn.opacity(0.55), lineWidth: 1.1))
                    }

                    Button {
                        vm.bleManager.toggleScanAndConnect()
                    } label: {
                        Label(vm.isDirectBleConnected ? "قطع بلوتوث" : "بلوتوث", systemImage: "dot.radiowaves.left.and.right")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .foregroundColor(LiquidPalette.skyPrimary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.84)))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(LiquidPalette.skyBright.opacity(0.6), lineWidth: 1.1))
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .liquidGlassCard(cornerRadius: 22, tintStroke: LiquidPalette.skyIce.opacity(0.7), fillOpacity: 0.72)
    }

    // MARK: - نوار تب‌های کپسولی شیشه مایع
    private var segmentedTabBar: some View {
        let tabs = ["داشبورد و نقشه", "لرن اثر انگشت", "تنظیمات و امنیت"]
        return HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { idx in
                let active = vm.selectedTab == idx
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
                        vm.selectedTab = idx
                    }
                } label: {
                    Text(tabs[idx])
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundColor(active ? LiquidPalette.skyPrimary : LiquidPalette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(
                            Group {
                                if active {
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: [Color.white, Color(red: 0.88, green: 0.95, blue: 1.0)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                                .strokeBorder(LiquidPalette.skyBright, lineWidth: 1.2)
                                        )
                                        .shadow(color: LiquidPalette.skyPrimary.opacity(0.14), radius: 5, x: 0, y: 2)
                                }
                            }
                        )
                }
            }
        }
        .padding(4)
        .liquidGlassCard(cornerRadius: 17, tintStroke: Color.white.opacity(0.85), fillOpacity: 0.50)
    }

    private var batteryCutEmergencyBanner: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("🚨 هشدار فوری سرقت: باتری اصلی خودرو قطع شد!")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundColor(LiquidPalette.crimsonOff)

            let pctTxt = vm.backupBatteryPercent >= 0 ? "\(vm.backupBatteryPercent)%" : "فعال"
            let voltTxt = vm.backupBatteryVolts > 0.1 ? String(format: " (%.2fV)", vm.backupBatteryVolts) : ""
            Text("🕒 ساعت قطع شدن: \(vm.batteryCutTime.isEmpty ? "--:--:--" : vm.batteryCutTime)  •  🔋 شارژ باتری بکاپ: \(pctTxt)\(voltTxt)")
                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                .foregroundColor(LiquidPalette.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 13)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color(red: 1.0, green: 0.90, blue: 0.92).opacity(0.95)))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(LiquidPalette.crimsonOff, lineWidth: 1.6))
    }

    // MARK: - شیت‌ها
    private var backupBatteryDetailSheet: some View {
        ZStack {
            LiquidGlassMeshBackground()
            VStack(spacing: 12) {
                Text("🔋 وضعیت باتری بکاپ اضطراری (2S Li-Ion)")
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundColor(LiquidPalette.textPrimary)

                let pctTxt = vm.backupBatteryPercent >= 0 ? "\(vm.backupBatteryPercent)٪" : "در انتظار اتصال به خودرو"
                let voltTxt = vm.backupBatteryVolts > 0.1 ? String(format: "%.2f ولت", vm.backupBatteryVolts) : "--"
                VStack(alignment: .leading, spacing: 8) {
                    Text("• منبع تغذیه فعلی: \(vm.onBackupBattery ? "🚨 باتری بکاپ (برق اصلی قطع!)" : "✅ باتری ۱۲ ولت خودرو (عادی)")")
                    Text("• درصد شارژ باتری بکاپ: \(pctTxt)")
                    Text("• ولتاژ پک بکاپ: \(voltTxt)")
                    if !vm.batteryCutTime.isEmpty {
                        Text("• آخرین زمان قطع برق اصلی: \(vm.batteryCutTime)")
                    }
                }
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundColor(LiquidPalette.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .liquidGlassCard(cornerRadius: 18)

                Button("استعلام لحظه‌ای وضعیت باتری") {
                    vm.showBackupDetailsSheet = false
                    vm.sendCarCommand(directCmd: "CMD:STATUS", smsFallbackCode: "GPS", successNote: "وضعیت باتری بروزرسانی شد")
                }
                .buttonStyle(LiquidGlassFilledButtonStyle())
            }
            .padding(18)
        }
    }

    private var licensePromptSheet: some View {
        ZStack {
            LiquidGlassMeshBackground()
            VStack(spacing: 12) {
                Text("🔐 فعال‌سازی لایسنس اختصاصی برد")
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundColor(LiquidPalette.skyPrimary)

                Text("این برد هنوز با هیچ گوشی‌ای مچ نشده است. کد لایسنس برد را وارد کنید تا وای‌فای و بلوتوث خودرو فقط روی همین آیفون قفل شود:")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(LiquidPalette.textSecondary)
                    .multilineTextAlignment(.center)

                TextField("CG-EA73-4272", text: $licenseInputText)
                    .textInputAutocapitalization(.characters)
                    .environment(\.layoutDirection, .leftToRight)
                    .multilineTextAlignment(.center)
                    .liquidGlassInput()
                    .onAppear { licenseInputText = vm.savedBoardLicense }

                Button("ثبت لایسنس و قفل انحصاری روی این آیفون") {
                    vm.submitBoardLicensePairing(licenseInputText)
                }
                .buttonStyle(LiquidGlassFilledButtonStyle())
            }
            .padding(18)
        }
    }

    private var liveEnrollSheet: some View {
        ZStack {
            LiquidGlassMeshBackground()
            VStack(spacing: 14) {
                Image(systemName: "touchid")
                    .font(.system(size: 42))
                    .foregroundColor(LiquidPalette.skyPrimary)

                Text("لرن زنده اثر انگشت (\(vm.enrollSlotTitle))")
                    .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                    .foregroundColor(LiquidPalette.textPrimary)

                Text(vm.enrollStepMessage)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(LiquidPalette.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(12)
                    .frame(maxWidth: .infinity)
                    .liquidGlassCard(cornerRadius: 16)

                Button("بستن") { vm.enrollDialogVisible = false }
                    .buttonStyle(LiquidGlassOutlinedButtonStyle())
            }
            .padding(18)
        }
    }

    private var manualCoordsSheet: some View {
        ZStack {
            LiquidGlassMeshBackground()
            VStack(spacing: 11) {
                Text("🧭 مسیریابی از روی مختصات یا متن پیامک")
                    .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                    .foregroundColor(LiquidPalette.textPrimary)

                Text("مختصات جغرافیایی (مثلاً 35.6892, 51.3890) یا متن پیامک دریافتی از خودرو را وارد یا از کلیپ‌بورد بچسبانید:")
                    .font(.system(size: 12))
                    .foregroundColor(LiquidPalette.textSecondary)
                    .multilineTextAlignment(.center)

                TextField("35.689200, 51.389000", text: $manualCoordsText)
                    .environment(\.layoutDirection, .leftToRight)
                    .liquidGlassInput()

                Button("چسباندن خودکار پیامک / مختصات از کلیپ‌بورد آیفون") {
                    if let str = UIPasteboard.general.string, !str.isEmpty {
                        manualCoordsText = str
                    }
                }
                .buttonStyle(LiquidGlassOutlinedButtonStyle(height: 38))

                HStack(spacing: 8) {
                    Button("مسیریابی زنده تا مقصد") {
                        vm.applyManualCoordinatesInput(manualCoordsText, startRoute: true)
                        vm.showManualCoordsSheet = false
                    }
                    .buttonStyle(LiquidGlassFilledButtonStyle(height: 44))

                    Button("فقط نمایش") {
                        vm.applyManualCoordinatesInput(manualCoordsText, startRoute: false)
                        vm.showManualCoordsSheet = false
                    }
                    .buttonStyle(LiquidGlassOutlinedButtonStyle(height: 44))
                }
            }
            .padding(18)
        }
    }
}
