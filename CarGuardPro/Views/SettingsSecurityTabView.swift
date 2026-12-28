import SwiftUI

struct SettingsSecurityTabView: View {
    @EnvironmentObject var vm: CarGuardViewModel
    @State private var licenseDraft: String = ""
    @State private var wifiSsidDraft: String = ""
    @State private var wifiPassDraft: String = ""
    @State private var newPinDraft: String = ""
    @State private var ownerPhoneDraft: String = ""
    @State private var carSimDraft: String = ""
    @State private var topicDraft: String = ""
    @State private var apnDraft: String = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                licenseSection
                wifiSection
                appLockSection
                ownerPhoneSection
                simAndGprsSection
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 18)
        }
        .onAppear {
            licenseDraft = vm.savedBoardLicense
            wifiSsidDraft = vm.carWifiSsid
            wifiPassDraft = vm.carWifiPass
            ownerPhoneDraft = vm.ownerPhone
            carSimDraft = vm.carSimPhone
            topicDraft = vm.liveTopic
            apnDraft = vm.carApn
        }
    }

    private var licenseSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("🔐 لایسنس اختصاصی برد و مچ انحصاری گوشی")
                .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                .foregroundColor(LiquidPalette.skyPrimary)

            Text(vm.boardPairedConfirmed
                 ? "● این آیفون با موفقیت با لایسنس برد (\(vm.savedBoardLicense)) مچ و قفل شده است. سایر گوشی‌ها مسدود هستند."
                 : "با وارد کردن کد لایسنس برد، وای‌فای و بلوتوث خودرو فقط روی همین آیفون قفل می‌شود.")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(vm.boardPairedConfirmed ? LiquidPalette.emeraldOn : LiquidPalette.textSecondary)

            TextField("کد لایسنس برد (مثال: CG-EA73-4272)", text: $licenseDraft)
                .textInputAutocapitalization(.characters)
                .environment(\.layoutDirection, .leftToRight)
                .liquidGlassInput()

            HStack(spacing: 8) {
                Button("مچ و قفل برد روی این آیفون") {
                    vm.submitBoardLicensePairing(licenseDraft)
                }
                .buttonStyle(LiquidGlassFilledButtonStyle(height: 45))

                Button("آزادسازی مچ") {
                    vm.unpairBoardLicense()
                }
                .buttonStyle(LiquidGlassOutlinedButtonStyle(
                    strokeColor: LiquidPalette.crimsonOff,
                    textColor: LiquidPalette.crimsonOff,
                    height: 45
                ))
                .frame(width: 105)
            }
        }
        .padding(15)
        .liquidGlassCard(cornerRadius: 20)
    }

    private var wifiSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("📶 تنظیمات وای‌فای خودرو (تغییر نام و رمز)")
                .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                .foregroundColor(LiquidPalette.emeraldOn)

            Text("نام و رمز هات‌اسپات وای‌فای برد خودرو را تغییر دهید (پیش‌فرض: CarGuard-WiFi / 12345678):")
                .font(.system(size: 11.5))
                .foregroundColor(LiquidPalette.textSecondary)

            TextField("نام جدید وای‌فای خودرو (SSID)", text: $wifiSsidDraft)
                .environment(\.layoutDirection, .leftToRight)
                .liquidGlassInput()

            TextField("رمز جدید وای‌فای (حداقل ۸ کاراکتر)", text: $wifiPassDraft)
                .environment(\.layoutDirection, .leftToRight)
                .liquidGlassInput()

            Button("اعمال نام و رمز جدید وای‌فای روی خودرو") {
                guard !wifiSsidDraft.isEmpty, wifiPassDraft.count >= 8 else {
                    vm.showToast("رمز وای‌فای باید حداقل ۸ کاراکتر باشد")
                    return
                }
                vm.carWifiSsid = wifiSsidDraft
                vm.carWifiPass = wifiPassDraft
                vm.sendCarCommand(
                    directCmd: "SET_WIFI:\(wifiSsidDraft)|\(wifiPassDraft)",
                    smsFallbackCode: "WIFI:\(wifiSsidDraft)|\(wifiPassDraft)",
                    successNote: "نام و رمز وای‌فای خودرو تغییر یافت"
                )
            }
            .buttonStyle(LiquidGlassFilledButtonStyle(
                topColor: Color(red: 0.06, green: 0.73, blue: 0.51),
                bottomColor: LiquidPalette.emeraldOn,
                height: 45
            ))
        }
        .padding(15)
        .liquidGlassCard(cornerRadius: 20)
    }

    private var appLockSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("🛡️ قفل ورود به اپلیکیشن (Face ID / Touch ID و رمز)")
                .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                .foregroundColor(LiquidPalette.skyPrimary)

            Toggle("ورود سریع با Face ID / Touch ID آیفون", isOn: $vm.phoneBiometricEnabled)
                .font(.system(size: 12.5, weight: .bold))
                .foregroundColor(LiquidPalette.textPrimary)
                .tint(LiquidPalette.skyBright)

            SecureField("تعیین رمز عبور جدید ورود به برنامه", text: $newPinDraft)
                .environment(\.layoutDirection, .leftToRight)
                .liquidGlassInput()

            Button("ذخیره رمز ورود جدید اپلیکیشن") {
                let clean = TelemetryParser.normalizeDigits(newPinDraft.trimmingCharacters(in: .whitespaces))
                guard clean.count >= 4 else {
                    vm.showToast("رمز ورود باید حداقل ۴ رقم یا کاراکتر باشد")
                    return
                }
                vm.savedAppPin = clean
                newPinDraft = ""
                vm.showToast("رمز ورود جدید ذخیره شد")
            }
            .buttonStyle(LiquidGlassFilledButtonStyle(height: 45))
        }
        .padding(15)
        .liquidGlassCard(cornerRadius: 20)
    }

    private var ownerPhoneSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("📱 قفل امنیتی شماره صاحب خودرو")
                .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                .foregroundColor(LiquidPalette.amberGold)

            Text("شماره موبایل خود را ثبت کنید تا دستگاه فقط دستورات پیامکی شماره صاحب خودرو را اجرا کند:")
                .font(.system(size: 11.5))
                .foregroundColor(LiquidPalette.textSecondary)

            TextField("09123456789", text: $ownerPhoneDraft)
                .keyboardType(.phonePad)
                .environment(\.layoutDirection, .leftToRight)
                .liquidGlassInput()

            HStack(spacing: 8) {
                Button("فعال‌سازی قفل روی این شماره") {
                    guard ownerPhoneDraft.filter(\.isNumber).count >= 10 else {
                        vm.showToast("شماره موبایل صاحب خودرو را کامل وارد کنید")
                        return
                    }
                    vm.ownerPhone = ownerPhoneDraft
                    vm.sendCarCommand(
                        directCmd: "SET_ADMIN:\(ownerPhoneDraft)",
                        smsFallbackCode: "ADMIN:\(ownerPhoneDraft)",
                        successNote: "قفل شماره صاحب خودرو فعال شد"
                    )
                }
                .buttonStyle(LiquidGlassFilledButtonStyle(
                    topColor: Color(red: 0.96, green: 0.62, blue: 0.04),
                    bottomColor: LiquidPalette.amberGold,
                    height: 45
                ))

                Button("لغو قفل") {
                    ownerPhoneDraft = ""
                    vm.ownerPhone = ""
                    vm.sendCarCommand(directCmd: "SET_ADMIN:CLEAR", smsFallbackCode: "ADMIN:CLEAR", successNote: "محدودیت شماره لغو شد")
                }
                .buttonStyle(LiquidGlassOutlinedButtonStyle(height: 45))
                .frame(width: 90)
            }
        }
        .padding(15)
        .liquidGlassCard(cornerRadius: 20)
    }

    private var simAndGprsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("🛰️ سیم‌کارت داخل خودرو (SIM800L) و اینترنت زنده")
                .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                .foregroundColor(LiquidPalette.textPrimary)

            TextField("شماره سیم‌کارت داخل خودرو (0935...)", text: $carSimDraft)
                .keyboardType(.phonePad)
                .environment(\.layoutDirection, .leftToRight)
                .liquidGlassInput()

            Text("کانال ردیابی لحظه‌به‌لحظه اینترنتی (GPRS Live):")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(LiquidPalette.textSecondary)

            TextField("sahand_car_tracker_c3", text: $topicDraft)
                .environment(\.layoutDirection, .leftToRight)
                .liquidGlassInput()

            Text("APN سیم‌کارت خودرو (ایرانسل: mtnirancell | همراه اول: mcinet):")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(LiquidPalette.textSecondary)

            TextField("mtnirancell", text: $apnDraft)
                .environment(\.layoutDirection, .leftToRight)
                .liquidGlassInput()

            Toggle("فالبک پیامکی در صورت قطع اینترنت سیم‌کارت", isOn: $vm.autoSmsFallback)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(LiquidPalette.textPrimary)
                .tint(LiquidPalette.skyBright)

            Button("ذخیره تنظیمات سیم‌کارت در اپلیکیشن") {
                vm.carSimPhone = carSimDraft.trimmingCharacters(in: .whitespaces)
                vm.liveTopic = topicDraft.trimmingCharacters(in: .whitespaces).isEmpty ? "sahand_car_tracker_c3" : topicDraft
                vm.carApn = apnDraft.trimmingCharacters(in: .whitespaces).isEmpty ? "mtnirancell" : apnDraft
                vm.restartLiveGprsStream()
                vm.showToast("تنظیمات با موفقیت ذخیره شد")
            }
            .buttonStyle(LiquidGlassFilledButtonStyle(height: 48))

            Button("ارسال و فعال‌سازی اینترنت زنده (GPRS) روی خودرو") {
                vm.carSimPhone = carSimDraft.trimmingCharacters(in: .whitespaces)
                vm.liveTopic = topicDraft.isEmpty ? "sahand_car_tracker_c3" : topicDraft
                vm.carApn = apnDraft.isEmpty ? "mtnirancell" : apnDraft
                if vm.isDirectConnected {
                    vm.sendLocalDirectCommand("SET_APN:\(vm.carApn)")
                    vm.sendLocalDirectCommand("SET_TOPIC:\(vm.liveTopic)")
                    vm.sendLocalDirectCommand("SET_GPRS:ON")
                    vm.showToast("ارسال زنده GPRS روی خودرو فعال شد!")
                } else {
                    vm.triggerSmsCommand("APN:\(vm.carApn)")
                }
                vm.restartLiveGprsStream()
            }
            .buttonStyle(LiquidGlassOutlinedButtonStyle(
                strokeColor: LiquidPalette.emeraldOn,
                textColor: LiquidPalette.emeraldOn,
                height: 45
            ))
        }
        .padding(15)
        .liquidGlassCard(cornerRadius: 20)
    }
}
