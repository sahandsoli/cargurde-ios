import SwiftUI

struct FingerprintsTabView: View {
    @EnvironmentObject var vm: CarGuardViewModel
    @State private var renamingSlot: Int?
    @State private var renameText: String = ""
    @State private var confirmClearAll: Bool = false

    var body: some View {
        VStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Text("مدیریت بیومتریک و لرن ۱۰ اثر انگشت مجاز")
                    .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                    .foregroundColor(LiquidPalette.textPrimary)

                Text("داخل خودرو با «وای‌فای» یا «بلوتوث» وصل شوید تا مراحل گذاشتن و برداشتن انگشت به‌صورت زنده روی صفحه نمایش داده شود.")
                    .font(.system(size: 11.5))
                    .foregroundColor(LiquidPalette.textSecondary)

                HStack(spacing: 8) {
                    Button("بروزرسانی لیست ۱۰ جایگاه") {
                        vm.sendCarCommand(directCmd: "CMD:SLOTS", smsFallbackCode: "LIST", successNote: "لیست اثر انگشت‌ها بروزرسانی شد")
                    }
                    .buttonStyle(LiquidGlassOutlinedButtonStyle(height: 39))

                    Button("پاکسازی همه") {
                        confirmClearAll = true
                    }
                    .buttonStyle(LiquidGlassOutlinedButtonStyle(
                        strokeColor: LiquidPalette.crimsonOff,
                        textColor: LiquidPalette.crimsonOff,
                        height: 39
                    ))
                    .frame(width: 110)
                }
                .padding(.top, 4)
            }
            .padding(14)
            .liquidGlassCard(cornerRadius: 20)

            ScrollView {
                LazyVStack(spacing: 9) {
                    ForEach(1...10, id: \.self) { slotId in
                        slotRow(slotId: slotId)
                    }
                }
                .padding(.bottom, 12)
            }
        }
        .padding(.horizontal, 12)
        .alert("پاکسازی تمام اثر انگشت‌ها", isPresented: $confirmClearAll) {
            Button("بله، حذف همه", role: .destructive) {
                if !vm.sendLocalDirectCommand("CLEAR_ALL") {
                    vm.showToast("برای حذف یکجا، با وای‌فای یا بلوتوث به خودرو وصل شوید")
                }
            }
            Button("انصراف", role: .cancel) {}
        } message: {
            Text("آیا تمام ۱۰ اثر انگشت ذخیره شده در سنسور خودرو پاک شوند؟")
        }
        .alert("نام‌گذاری جایگاه", isPresented: Binding(
            get: { renamingSlot != nil },
            set: { if !$0 { renamingSlot = nil } }
        )) {
            TextField("مثلاً: صاحب خودرو - انگشت اشاره", text: $renameText)
            Button("ذخیره") {
                if let s = renamingSlot {
                    vm.renameSlot(s, newName: renameText)
                }
                renamingSlot = nil
            }
            Button("انصراف", role: .cancel) { renamingSlot = nil }
        }
    }

    private func slotRow(slotId: Int) -> some View {
        let isUsed = vm.occupiedFingerSlots.contains(slotId)
        let title = vm.slotCustomName(slotId)
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Button {
                    renameText = title
                    renamingSlot = slotId
                } label: {
                    Text("\(title)  ✎")
                        .font(.system(size: 13.8, weight: .heavy, design: .rounded))
                        .foregroundColor(LiquidPalette.textPrimary)
                }

                Text(isUsed ? "● ثبت شده و فعال" : "○ خالی (آماده ثبت)")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(isUsed ? LiquidPalette.emeraldOn : LiquidPalette.textMuted)
            }

            Spacer()

            Button(isUsed ? "لرن مجدد" : "لرن اثر انگشت") {
                vm.startEnroll(slotId: slotId)
            }
            .buttonStyle(LiquidGlassFilledButtonStyle(height: 38))
            .frame(width: 112)

            Button("حذف") {
                vm.deleteSlot(slotId)
            }
            .buttonStyle(LiquidGlassFilledButtonStyle(
                topColor: Color(red: 0.96, green: 0.25, blue: 0.37),
                bottomColor: LiquidPalette.crimsonOff,
                height: 38
            ))
            .frame(width: 62)
        }
        .padding(13)
        .liquidGlassCard(
            cornerRadius: 18,
            tintStroke: isUsed ? LiquidPalette.emeraldOn : LiquidPalette.skyIce.opacity(0.65)
        )
    }
}
