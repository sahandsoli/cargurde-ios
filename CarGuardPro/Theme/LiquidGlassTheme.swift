import SwiftUI

// MARK: - پالت رنگی شیشه مایع آبی روشن (iOS Liquid Glass Light-Blue Palette)
enum LiquidPalette {
    static let canvasTop = Color(red: 0.91, green: 0.965, blue: 1.00)      // #E8F6FF
    static let canvasMid = Color(red: 0.824, green: 0.925, blue: 1.00)     // #D2ECFF
    static let canvasBottom = Color(red: 0.78, green: 0.902, blue: 1.00)   // #C7E6FF

    static let textPrimary = Color(red: 0.043, green: 0.145, blue: 0.271)  // #0B2545
    static let textSecondary = Color(red: 0.208, green: 0.361, blue: 0.49) // #355C7D
    static let textMuted = Color(red: 0.369, green: 0.510, blue: 0.639)    // #5E82A3

    static let skyPrimary = Color(red: 0.008, green: 0.518, blue: 0.780)   // #0284C7
    static let skyBright = Color(red: 0.055, green: 0.647, blue: 0.914)    // #0EA5E9
    static let skyIce = Color(red: 0.220, green: 0.741, blue: 0.973)       // #38BDF8

    static let emeraldOn = Color(red: 0.020, green: 0.588, blue: 0.412)    // #059669
    static let crimsonOff = Color(red: 0.882, green: 0.114, blue: 0.282)   // #E11D48
    static let amberGold = Color(red: 0.851, green: 0.467, blue: 0.024)    // #D97706
}

// MARK: - بوم متحرک شیشه مایع آبی روشن (Animated Liquid Glass Mesh & Orbs)
struct LiquidGlassMeshBackground: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate * 0.38
            Canvas { context, size in
                let rect = CGRect(origin: .zero, size: size)
                context.fill(
                    Path(rect),
                    with: .linearGradient(
                        Gradient(colors: [
                            LiquidPalette.canvasTop,
                            LiquidPalette.canvasMid,
                            Color(red: 0.89, green: 0.957, blue: 1.0),
                            LiquidPalette.canvasBottom
                        ]),
                        startPoint: .zero,
                        endPoint: CGPoint(x: size.width, y: size.height)
                    )
                )

                let minDim = min(size.width, size.height)
                drawOrb(
                    context: &context,
                    center: CGPoint(
                        x: size.width * (0.18 + 0.08 * cos(t)),
                        y: size.height * (0.14 + 0.05 * sin(t))
                    ),
                    radius: minDim * 0.65,
                    color: LiquidPalette.skyIce.opacity(0.46)
                )
                drawOrb(
                    context: &context,
                    center: CGPoint(
                        x: size.width * (0.85 + 0.07 * sin(t * 0.9 + 1.1)),
                        y: size.height * (0.28 + 0.06 * cos(t * 0.9))
                    ),
                    radius: minDim * 0.58,
                    color: LiquidPalette.skyBright.opacity(0.38)
                )
                drawOrb(
                    context: &context,
                    center: CGPoint(
                        x: size.width * (0.24 + 0.09 * sin(t + 2.3)),
                        y: size.height * (0.76 + 0.05 * cos(t + 0.8))
                    ),
                    radius: minDim * 0.68,
                    color: Color(red: 0.376, green: 0.647, blue: 0.980).opacity(0.40)
                )
                drawOrb(
                    context: &context,
                    center: CGPoint(
                        x: size.width * (0.78 + 0.06 * cos(t + 3.7)),
                        y: size.height * (0.86 + 0.04 * sin(t + 1.9))
                    ),
                    radius: minDim * 0.54,
                    color: Color.white.opacity(0.55)
                )
            }
            .ignoresSafeArea()
        }
    }

    private func drawOrb(context: inout GraphicsContext, center: CGPoint, radius: CGFloat, color: Color) {
        let orbRect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        context.fill(
            Path(ellipseIn: orbRect),
            with: .radialGradient(
                Gradient(colors: [color, color.opacity(0.25), .clear]),
                center: center,
                startRadius: 0,
                endRadius: radius
            )
        )
    }
}

// MARK: - کارت شیشه مایع چندلایه با بازتاب منشوری (Specular Liquid Glass Card Modifier)
struct LiquidGlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 22
    var tintStroke: Color = LiquidPalette.skyIce.opacity(0.55)
    var fillOpacity: Double = 0.64

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial)

                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(fillOpacity + 0.16),
                                    Color(red: 0.92, green: 0.97, blue: 1.0).opacity(fillOpacity),
                                    Color.white.opacity(fillOpacity + 0.08)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.95),
                                tintStroke,
                                Color.white.opacity(0.75),
                                tintStroke.opacity(0.65)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.35
                    )
            )
            .shadow(color: LiquidPalette.skyPrimary.opacity(0.11), radius: 14, x: 0, y: 6)
    }
}

extension View {
    func liquidGlassCard(
        cornerRadius: CGFloat = 22,
        tintStroke: Color = LiquidPalette.skyIce.opacity(0.55),
        fillOpacity: Double = 0.64
    ) -> some View {
        modifier(LiquidGlassCardModifier(cornerRadius: cornerRadius, tintStroke: tintStroke, fillOpacity: fillOpacity))
    }
}

// MARK: - استایل فیلد ورودی شیشه‌ای (Liquid Glass TextField)
struct LiquidGlassInputModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 14)
            .frame(height: 46)
            .foregroundColor(LiquidPalette.textPrimary)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(0.82))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(LiquidPalette.skyIce.opacity(0.52), lineWidth: 1.15)
            )
    }
}

extension View {
    func liquidGlassInput() -> some View {
        modifier(LiquidGlassInputModifier())
    }
}

// MARK: - استایل دکمه کپسولی براق شیشه مایع (Liquid Glass Glossy Button)
struct LiquidGlassFilledButtonStyle: ButtonStyle {
    var topColor: Color = LiquidPalette.skyIce
    var bottomColor: Color = LiquidPalette.skyPrimary
    var height: CGFloat = 48

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13.5, weight: .bold, design: .rounded))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [topColor, bottomColor],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    // بازتاب براق بالای کپسول
                    VStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.38), Color.white.opacity(0.0)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: height * 0.45)
                            .padding(.horizontal, 2)
                            .padding(.top, 1.5)
                        Spacer()
                    }
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.45), lineWidth: 1)
            )
            .shadow(color: bottomColor.opacity(0.28), radius: 9, x: 0, y: 4)
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

struct LiquidGlassOutlinedButtonStyle: ButtonStyle {
    var strokeColor: Color = LiquidPalette.skyBright
    var textColor: Color = LiquidPalette.skyPrimary
    var height: CGFloat = 42

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .bold, design: .rounded))
            .foregroundColor(textColor)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Color.white.opacity(0.78))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(strokeColor.opacity(0.65), lineWidth: 1.2)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.75), value: configuration.isPressed)
    }
}
