import SwiftUI

struct LockScreenView: View {
    @EnvironmentObject var vm: CarGuardViewModel
    @State private var pinInput: String = ""

    var body: some View {
        ZStack {
            LiquidGlassMeshBackground()

            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.white, LiquidPalette.skyIce.opacity(0.45)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 118, height: 118)
                        .overlay(Circle().stroke(LiquidPalette.skyBright.opacity(0.75), lineWidth: 2))
                        .shadow(color: LiquidPalette.skyPrimary.opacity(0.22), radius: 16, x: 0, y: 8)

                    Image(systemName: "car.circle.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 86, height: 86)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [LiquidPalette.skyBright, LiquidPalette.skyPrimary],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }

                Text("محافظ هوشمند خودرو")
                    .font(.system(size: 23, weight: .heavy, design: .rounded))
                    .foregroundColor(LiquidPalette.textPrimary)

                Text("برای ورود به پنل شیشه مایع خودرو، از Face ID / Touch ID آیفون استفاده کنید یا رمز برنامه را وارد نمایید")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(LiquidPalette.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)

                VStack(spacing: 12) {
                    SecureField("رمز ورود به برنامه", text: $pinInput)
                        .multilineTextAlignment(.center)
                        .liquidGlassInput()

                    if vm.savedAppPin == "1234" {
                        Text("رمز اولیه پیش‌فرض: 1234 (قابل تغییر در تب تنظیمات)")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(LiquidPalette.skyPrimary)
                    }

                    Button("ورود با رمز عبور") {
                        vm.unlockWithPin(pinInput)
                    }
                    .buttonStyle(LiquidGlassFilledButtonStyle(height: 50))

                    Button {
                        vm.unlockWithBiometric()
                    } label: {
                        Label("ورود با Face ID / Touch ID آیفون", systemImage: "faceid")
                    }
                    .buttonStyle(LiquidGlassOutlinedButtonStyle(height: 50))
                }
                .padding(20)
                .liquidGlassCard(cornerRadius: 24, tintStroke: LiquidPalette.skyBright.opacity(0.75), fillOpacity: 0.72)
            }
            .padding(26)
        }
        .onAppear {
            if vm.phoneBiometricEnabled && !vm.isAppUnlocked {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    if !vm.isAppUnlocked { vm.unlockWithBiometric() }
                }
            }
        }
    }
}
