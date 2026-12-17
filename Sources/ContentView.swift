import SwiftUI

enum Toy: Int, CaseIterable, Identifiable {
    case spin, zipper, ball, shatter, buddy, bubbles, breathe, maze, spinner, gravity, cradle, pool, snake, chat

    var id: Int { rawValue }

    var name: String {
        switch self {
        case .spin: return "Spin Dial"
        case .zipper: return "Zipper"
        case .ball: return "Glow Ball"
        case .shatter: return "Shatter"
        case .buddy: return "Buddy"
        case .bubbles: return "Bubble Wrap"
        case .breathe: return "Breathe"
        case .maze: return "Tilt Maze"
        case .spinner: return "Fidget Spinner"
        case .gravity: return "Gravity Ball"
        case .cradle: return "Newton's Cradle"
        case .pool: return "Mini Pool"
        case .snake: return "Snake"
        case .chat: return "Chat with Orby"
        }
    }

    var hint: String {
        switch self {
        case .spin: return "Spin it with your finger and let it fly"
        case .zipper: return "Drag the slider down to unzip"
        case .ball: return "Drag the ball around, tap for ripples"
        case .shatter: return "Tap anywhere to crack the ice"
        case .buddy: return "Hold your finger on Buddy to make him happy"
        case .bubbles: return "Pop every bubble, slide to pop many"
        case .breathe: return "Follow the circle, tap to pause"
        case .maze: return "Tilt your phone to roll the ball into the glowing centre"
        case .spinner: return "Flick the three arms and watch it spin"
        case .gravity: return "Tilt your phone, or hold the ball with your finger"
        case .cradle: return "Pull a ball sideways, let go, and listen"
        case .pool: return "Drag back from the orange ball and let go to shoot"
        case .snake: return "Swipe to steer, eat the red dots"
        case .chat: return "Chat with Orby. Tap the face to say hi"
        }
    }

    var color: Color {
        switch self {
        case .spin: return Color(hex: 0x8FD8FF)
        case .zipper: return Color(hex: 0xFFB86B)
        case .ball: return Color(hex: 0xB58CFF)
        case .shatter: return Color(hex: 0x7FF0D0)
        case .buddy: return Color(hex: 0xFF8FC8)
        case .bubbles: return Color(hex: 0x9DFF7A)
        case .breathe: return Color(hex: 0x7AA8FF)
        case .maze: return Color(hex: 0xFF7A6B)
        case .spinner: return Color(hex: 0xC9B8FF)
        case .gravity: return Color(hex: 0xE6E0F5)
        case .cradle: return Color(hex: 0xFFD166)
        case .pool: return Color(hex: 0xDCE4FF)
        case .snake: return Color(hex: 0xD7FF5A)
        case .chat: return Color(hex: 0xFF9ACB)
        }
    }

    func makeSim() -> ToySim {
        switch self {
        case .spin: return SpinSim(color: color)
        case .zipper: return ZipperSim(color: color)
        case .ball: return BallSim(color: color)
        case .shatter: return ShatterSim(color: color)
        case .buddy: return BuddySim(color: color)
        case .bubbles: return BubbleSim(color: color)
        case .breathe: return BreatheSim(color: color)
        case .maze: return MazeSim(color: color)
        case .spinner: return SpinnerSim(color: color)
        case .gravity: return GravityBallSim(color: color)
        case .cradle: return CradleSim(color: color)
        case .pool: return PoolSim(color: color)
        case .snake: return SnakeSim(color: color)
        case .chat: return OrbyFaceSim(color: color)
        }
    }
}

struct ContentView: View {
    @AppStorage("lastToy") private var index = 0   // reopens the game you were on
    @AppStorage("sound") private var sound = true
    @AppStorage("haptics") private var haptics = true
    @State private var typing = false

    private var toy: Toy { Toy.allCases[min(max(index, 0), Toy.allCases.count - 1)] }
    private var compact: Bool { typing && toy == .chat }

    var body: some View {
        ZStack {
            RadialGradient(colors: [toy.color.opacity(0.3), Color(hex: 0x0E0D0B)],
                           center: .center, startRadius: 0, endRadius: 520)
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 0.5), value: index)

            VStack(spacing: compact ? 10 : 22) {
                if !compact {
                    Text("ORBYT")
                        .font(.caption.weight(.bold))
                        .tracking(5)
                        .foregroundColor(.white.opacity(0.55))
                }

                DeviceView(toy: toy, maxSide: toy == .chat ? (compact ? 170 : 250) : 380)
                    .padding(.horizontal, 26)

                if !compact { navBar }

                if toy == .chat {
                    OrbyChatPanel(typing: $typing, accent: toy.color)
                } else {
                    Text(toy.hint)
                        .font(.footnote)
                        .foregroundColor(.white.opacity(0.5))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 30)

                    HStack(spacing: 16) {
                        toggle(sound ? "speaker.wave.2.fill" : "speaker.slash.fill", on: sound) { sound.toggle() }
                        toggle(haptics ? "iphone.radiowaves.left.and.right" : "iphone.slash", on: haptics) {
                            haptics.toggle()
                            Haptics.shared.tap()
                        }
                    }
                }
            }
            .padding(.bottom, 6)
            .animation(.easeInOut(duration: 0.25), value: typing)
        }
        .preferredColorScheme(.dark)
    }

    private var navBar: some View {
        HStack(spacing: 12) {
            roundButton("chevron.left") { go(-1) }
            VStack(spacing: 7) {
                Text(toy.name)
                    .font(.system(.headline, design: .rounded))
                    .foregroundColor(.white)
                HStack(spacing: 6) {
                    ForEach(Toy.allCases) { t in
                        Capsule()
                            .fill(t == toy ? toy.color : Color.white.opacity(0.3))
                            .frame(width: t == toy ? 16 : 6, height: 6)
                    }
                }
                .animation(.spring(response: 0.35, dampingFraction: 0.7), value: index)
            }
            .frame(minWidth: 130)
            roundButton("chevron.right") { go(1) }
        }
        .padding(8)
        .background(.ultraThinMaterial, in: Capsule())
    }

    private func go(_ d: Int) {
        typing = false
        index = (index + d + Toy.allCases.count) % Toy.allCases.count
        Haptics.shared.select()
        Synth.shared.tone(700, 0.04, .square, 0.05)
    }

    private func roundButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.title3.weight(.semibold))
                .foregroundColor(.black)
                .frame(width: 46, height: 46)
                .background(Circle().fill(Color.white))
        }
        .buttonStyle(PressStyle())
    }

    private func toggle(_ icon: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundColor(on ? toy.color : .white.opacity(0.5))
                .frame(width: 44, height: 44)
                .background(.ultraThinMaterial, in: Circle())
        }
        .buttonStyle(PressStyle())
    }
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct DeviceView: View {
    let toy: Toy
    var maxSide: CGFloat = 380
    @ObservedObject private var chat = OrbyModel.shared

    init(toy: Toy, maxSide: CGFloat = 380) {
        self.toy = toy
        self.maxSide = maxSide
    }

    private let gold = AngularGradient(colors: [
        Color(hex: 0x7A5A12), Color(hex: 0xFFE9A3), Color(hex: 0xC99A2E), Color(hex: 0xFFF3C4),
        Color(hex: 0x8A6418), Color(hex: 0xE8C25A), Color(hex: 0x7A5A12)
    ], center: .center, angle: .degrees(210))

    private var locked: Bool { toy == .chat && chat.status != .ready }

    var body: some View {
        ZStack {
            Circle()
                .fill(gold)
                .shadow(color: .black.opacity(0.6), radius: 20, x: 0, y: 14)
                .shadow(color: toy.color.opacity(0.45), radius: 40)
            Circle()
                .strokeBorder(Color.white.opacity(0.35), lineWidth: 1.5)
            Circle()
                .fill(Color.black)
                .padding(13)
            if locked {
                VStack(spacing: 10) {
                    Image(systemName: "key.fill")
                        .font(.system(size: 40))
                        .foregroundColor(toy.color)
                        .shadow(color: toy.color, radius: 10)
                    Text("Add your Gemini key\nto wake Orby up")
                        .font(.system(.footnote, design: .rounded).weight(.semibold))
                        .multilineTextAlignment(.center)
                        .foregroundColor(.white.opacity(0.6))
                }
            } else {
                ToyCanvas(make: toy.makeSim)
                    .id(toy)
                    .clipShape(Circle())
                    .padding(16)
            }
            Circle()
                .fill(LinearGradient(colors: [Color.white.opacity(0.13), .clear], startPoint: .topLeading, endPoint: .center))
                .padding(16)
                .allowsHitTesting(false)
        }
        .overlay(alignment: .trailing) {
            Circle()
                .fill(toy.color)
                .frame(width: 7, height: 7)
                .shadow(color: toy.color, radius: 5)
                .padding(.trailing, 3)
                .allowsHitTesting(false)
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: maxSide)
    }
}
