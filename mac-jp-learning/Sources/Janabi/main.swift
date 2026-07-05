import SwiftUI
import AppKit

// MARK: - 日文單字庫
struct Vocab {
    let jp: String
    let reading: String
    let meaning: String
}

// 載入 vocabulary.json：key 當單字，value 剖析開頭 "(読み[音調])" 當 reading，其餘當 meaning
private func loadVocabList() -> [Vocab] {
    guard let url = Bundle.module.url(forResource: "vocabulary", withExtension: "json"),
          let data = try? Data(contentsOf: url),
          let dict = try? JSONSerialization.jsonObject(with: data) as? [String: String]
    else {
        return [Vocab(jp: "犬", reading: "いぬ", meaning: "狗")]
    }

    let digits = CharacterSet.decimalDigits
    return dict.compactMap { key, value in
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if trimmed.hasPrefix("("), let close = trimmed.firstIndex(of: ")") {
            let rawReading = trimmed[trimmed.index(after: trimmed.startIndex)..<close]
            let reading = String(rawReading).components(separatedBy: digits).joined()
            let rest = trimmed[trimmed.index(after: close)...]
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return Vocab(jp: key, reading: reading, meaning: rest.isEmpty ? String(rawReading) : rest)
        }
        return Vocab(jp: key, reading: "", meaning: trimmed)
    }
}

let vocabList: [Vocab] = loadVocabList()

// MARK: - Janabi 狀態
@MainActor
class JanabiState: ObservableObject {
    @Published var x: CGFloat = 200
    @Published var facingLeft = false
    @Published var isPaused = false
    @Published var bobOffset: CGFloat = 0
    @Published var walkFrame: Int = 0
    @Published var showQuestion = false
    @Published var currentVocab: Vocab?

    private var direction: CGFloat = 1
    private var walkTimer: Timer?
    private var animTimer: Timer?
    private var questionTimer: Timer?
    private var dismissTimer: Timer?
    private var screenWidth: CGFloat = 1440

    func start(screenWidth: CGFloat) {
        self.screenWidth = screenWidth
        self.x = screenWidth / 2

        // 走路：每 30ms 移動一點
        walkTimer = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in self.walkStep() }
        }

        // 走路動畫（2-frame bob + 腳交換）
        var frame = 0
        animTimer = Timer.scheduledTimer(withTimeInterval: 0.18, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                frame += 1
                if !self.isPaused {
                    self.walkFrame = frame % 2
                    self.bobOffset = (frame % 2 == 0) ? 0 : -2
                }
            }
        }

        scheduleNextQuestion()
    }

    private func walkStep() {
        guard !isPaused else { return }

        x += direction * 1.2

        let minX: CGFloat = 50
        let maxX: CGFloat = screenWidth - 100

        if x >= maxX {
            x = maxX
            direction = -1
        } else if x <= minX {
            x = minX
            direction = 1
        }

        // 只要方向改變，角色面向就立刻同步
        facingLeft = direction < 0
    }

    func scheduleNextQuestion() {
        let delay = Double.random(in: 20...35)
        questionTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                guard !self.isPaused else { return }
                self.showVocab()
            }
        }
    }

    func showVocab() {
        guard !isPaused else { return }
        isPaused = true
        currentVocab = vocabList.randomElement()!
        showQuestion = true

        dismissTimer?.invalidate()
        dismissTimer = Timer.scheduledTimer(withTimeInterval: 7.0, repeats: false) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in self.dismissVocab() }
        }
    }

    func dismissVocab() {
        guard showQuestion else { return }
        dismissTimer?.invalidate()
        showQuestion = false
        isPaused = false
        scheduleNextQuestion()
    }
}

// MARK: - 角色造型切換
// 改這個 currentStyle 即可切換造型
private enum CharacterStyle { case janabi, daruma, blob }
private let currentStyle: CharacterStyle = .blob

// MARK: - Janabi 像素角色（16×14）
// Palette slot：0=透明, 1=描邊, 2=主體色, 3=副色（臉/亮面/腹）, 4=眼/眉
// Janabi：紫灰身 / 淡丁香腹 / 頭頂獨角 / 左右不對稱眼；2-frame 走路 + bob
// Daruma：紅身 / 白臉 / 黑眉眼；單 frame，view 層用 rotation 做左右微傾（wobble）
// Blob  ：桃色圓球；2-frame 走路（底部腳位置互換）+ bob 上下浮動

private let spriteFramesJanabi: [[[Int]]] = [
    // Frame 0
    [
        [0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0],
        [0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0],
        [0,0,0,0,0,1,2,2,2,1,0,0,0,0,0,0],
        [0,0,0,0,1,2,2,2,2,2,1,0,0,0,0,0],
        [0,0,0,1,2,2,2,2,2,2,2,1,0,0,0,0],
        [0,0,1,2,2,2,2,2,2,2,2,2,1,0,0,0],
        [0,1,2,2,2,4,2,2,4,4,2,2,2,1,0,0],
        [0,1,2,2,2,2,2,2,2,2,2,2,2,1,0,0],
        [1,2,3,3,3,3,3,3,3,3,3,3,3,3,2,1],
        [1,2,3,3,3,3,3,3,3,3,3,3,3,3,2,1],
        [0,1,2,3,3,3,3,3,3,3,3,3,3,2,1,0],
        [0,0,1,2,3,3,3,3,3,3,3,3,2,1,0,0],
        [0,0,0,1,2,3,3,3,3,3,3,2,1,0,0,0],
        [0,0,0,0,1,1,0,0,0,0,1,1,0,0,0,0],
    ],
    // Frame 1（腳位置往內收一格）
    [
        [0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0],
        [0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0],
        [0,0,0,0,0,1,2,2,2,1,0,0,0,0,0,0],
        [0,0,0,0,1,2,2,2,2,2,1,0,0,0,0,0],
        [0,0,0,1,2,2,2,2,2,2,2,1,0,0,0,0],
        [0,0,1,2,2,2,2,2,2,2,2,2,1,0,0,0],
        [0,1,2,2,2,4,2,2,4,4,2,2,2,1,0,0],
        [0,1,2,2,2,2,2,2,2,2,2,2,2,1,0,0],
        [1,2,3,3,3,3,3,3,3,3,3,3,3,3,2,1],
        [1,2,3,3,3,3,3,3,3,3,3,3,3,3,2,1],
        [0,1,2,3,3,3,3,3,3,3,3,3,3,2,1,0],
        [0,0,1,2,3,3,3,3,3,3,3,3,2,1,0,0],
        [0,0,0,1,2,3,3,3,3,3,3,2,1,0,0,0],
        [0,0,0,0,0,1,1,0,0,1,1,0,0,0,0,0],
    ],
]

private let spriteFramesDaruma: [[[Int]]] = [
    [
        [0,0,0,0,0,0,1,1,1,1,0,0,0,0,0,0],
        [0,0,0,0,0,1,2,2,2,2,1,0,0,0,0,0],
        [0,0,0,0,1,2,2,2,2,2,2,1,0,0,0,0],
        [0,0,0,1,2,3,3,3,3,3,3,2,1,0,0,0],
        [0,0,0,1,2,4,4,3,3,4,4,2,1,0,0,0],
        [0,0,0,1,2,3,4,3,3,4,3,2,1,0,0,0],
        [0,0,1,2,3,3,3,3,3,3,3,3,2,1,0,0],
        [0,0,1,2,2,3,3,3,3,3,3,2,2,1,0,0],
        [0,1,2,2,2,2,2,2,2,2,2,2,2,2,1,0],
        [0,1,2,2,2,2,2,2,2,2,2,2,2,2,1,0],
        [1,2,2,2,2,2,2,2,2,2,2,2,2,2,2,1],
        [1,2,2,2,2,2,2,2,2,2,2,2,2,2,2,1],
        [0,1,2,2,2,2,2,2,2,2,2,2,2,2,1,0],
        [0,0,1,1,1,1,1,1,1,1,1,1,1,1,0,0],
    ],
]

private let spriteFramesBlob: [[[Int]]] = [
    // Frame 0
    [
        [0,0,0,0,0,0,1,1,1,0,0,0,0,0,0,0],
        [0,0,0,0,0,1,2,2,1,0,0,0,0,0,0,0],
        [0,0,0,0,1,2,2,2,2,1,0,0,0,0,0,0],
        [0,0,0,1,2,2,3,2,2,2,1,0,0,0,0,0],
        [0,0,1,2,2,3,3,3,2,2,2,1,0,0,0,0],
        [0,1,2,2,3,3,3,3,3,2,2,2,1,0,0,0],
        [0,1,2,3,3,3,3,3,3,3,2,2,1,0,0,0],
        [1,2,2,3,3,4,3,3,4,3,3,2,2,1,0,0],
        [1,2,2,3,3,3,3,3,3,3,3,2,2,1,0,0],
        [0,1,2,2,3,3,3,3,3,3,2,2,2,1,0,0],
        [0,0,1,2,2,3,3,3,3,2,2,2,1,0,0,0],
        [0,0,0,1,2,2,3,3,2,2,2,1,0,0,0,0],
        [0,0,0,0,1,2,0,2,2,0,2,0,1,0,0,0],
        [0,0,0,0,0,1,1,0,1,1,0,1,0,0,0,0],
    ],

    // Frame 1
    [
        [0,0,0,0,0,0,1,1,1,0,0,0,0,0,0,0],
        [0,0,0,0,0,1,2,2,1,0,0,0,0,0,0,0],
        [0,0,0,0,1,2,2,2,2,1,0,0,0,0,0,0],
        [0,0,0,1,2,2,3,2,2,2,1,0,0,0,0,0],
        [0,0,1,2,2,3,3,3,2,2,2,1,0,0,0,0],
        [0,1,2,2,3,3,3,3,3,2,2,2,1,0,0,0],
        [1,2,2,3,3,3,3,3,3,3,2,2,2,1,0,0],
        [1,2,2,3,3,4,3,3,4,3,3,2,2,1,0,0],
        [0,1,2,3,3,3,3,3,3,3,3,2,2,1,0,0],
        [0,1,2,2,3,3,3,3,3,3,2,2,2,1,0,0],
        [0,1,2,2,3,3,3,3,3,2,2,2,1,0,0,0],
        [0,0,1,2,2,3,3,3,2,2,2,1,0,0,0,0],
        [0,0,0,1,2,0,2,2,0,2,0,2,1,0,0,0],
        [0,0,0,0,1,1,0,1,1,0,1,0,0,0,0,0],
    ],
]

private let spriteFrames: [[[Int]]] = {
    switch currentStyle {
    case .janabi: return spriteFramesJanabi
    case .daruma: return spriteFramesDaruma
    case .blob:   return spriteFramesBlob
    }
}()

struct PixelJanabiView: View {
    @ObservedObject var state: JanabiState

    private let pixel: CGFloat = 4

    private func color(for cell: Int) -> Color {
        switch currentStyle {
        case .janabi:
            switch cell {
            case 1: return Color(red: 0.22, green: 0.20, blue: 0.32) // 深紫灰邊
            case 2: return Color(red: 0.56, green: 0.55, blue: 0.74) // periwinkle 身
            case 3: return Color(red: 0.84, green: 0.80, blue: 0.92) // 淡丁香腹
            case 4: return Color(red: 0.12, green: 0.10, blue: 0.18) // 眼
            default: return .clear
            }
        case .daruma:
            switch cell {
            case 1: return Color(red: 0.15, green: 0.10, blue: 0.10) // 深邊框
            case 2: return Color(red: 0.80, green: 0.18, blue: 0.22) // 紅身
            case 3: return Color(red: 0.96, green: 0.93, blue: 0.88) // 白臉
            case 4: return Color(red: 0.08, green: 0.06, blue: 0.07) // 眉眼
            default: return .clear
            }
        case .blob:
            switch cell {
            case 1: return Color(red: 0.30, green: 0.22, blue: 0.24) // 柔和深邊框
            case 2: return Color(red: 0.98, green: 0.78, blue: 0.72) // 主體
            case 3: return Color(red: 1.00, green: 0.90, blue: 0.86) // 高光
            case 4: return Color(red: 0.18, green: 0.14, blue: 0.16) // 眼睛
            default: return .clear
            }
        }
    }

    var body: some View {
        let sprite = spriteFrames[state.walkFrame % spriteFrames.count]
        let cols = sprite[0].count
        let rows = sprite.count
        let width = CGFloat(cols) * pixel
        let height = CGFloat(rows) * pixel

        VStack(spacing: 1) {
            Canvas { context, _ in
                for (y, row) in sprite.enumerated() {
                    for (x, cell) in row.enumerated() {
                        guard cell != 0 else { continue }

                        let rect = CGRect(
                            x: CGFloat(x) * pixel,
                            y: CGFloat(y) * pixel,
                            width: pixel + 0.5,
                            height: pixel + 0.5
                        )

                        context.fill(Path(rect), with: .color(color(for: cell)))
                    }
                }
            }
            .frame(width: width, height: height)
            .offset(y: currentStyle == .daruma ? 0 : state.bobOffset)
            .rotationEffect(
                currentStyle == .daruma
                    ? .degrees(state.walkFrame == 0 ? -4 : 4)
                    : .zero,
                anchor: .bottom
            )
            .scaleEffect(x: state.facingLeft ? 1 : -1, y: 1, anchor: .center)

            Ellipse()
                .fill(Color.black.opacity(0.12))
                .frame(width: width * 0.40, height: pixel * 0.9)
                .blur(radius: 0.6)
        }
        .frame(width: 100)
        .contentShape(Rectangle())
        .onTapGesture {
            if state.showQuestion {
                state.dismissVocab()
            } else {
                state.showVocab()
            }
        }
    }
}

// MARK: - 單字卡（現代風）
private let cardWidth: CGFloat = 220
private let cardGap: CGFloat = 12
private let janabiHalfWidth: CGFloat = 40

private func cardLeftX(janabiX: CGFloat, facingLeft: Bool, containerWidth: CGFloat) -> CGFloat {
    let leftOption = janabiX - janabiHalfWidth - cardGap - cardWidth
    let rightOption = janabiX + janabiHalfWidth + cardGap
    let preferred = facingLeft ? leftOption : rightOption
    let fallback = facingLeft ? rightOption : leftOption
    let edge: CGFloat = 10
    if preferred >= edge && preferred + cardWidth <= containerWidth - edge {
        return preferred
    }
    return max(edge, min(containerWidth - cardWidth - edge, fallback))
}

struct VocabCard: View {
    @ObservedObject var state: JanabiState

    var body: some View {
        if let vocab = state.currentVocab {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(vocab.jp)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    if !vocab.reading.isEmpty {
                        Text(vocab.reading)
                            .font(.system(size: 11, weight: .regular))
                            .foregroundColor(.secondary)
                    }
                    Spacer(minLength: 0)
                }

                Text(vocab.meaning)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(.primary.opacity(0.82))
                    .lineSpacing(2)
                    .lineLimit(8)
                    .truncationMode(.tail)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(width: cardWidth, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(nsColor: .windowBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.black.opacity(0.06), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.12), radius: 16, x: 0, y: 6)
            .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
            .onTapGesture { state.dismissVocab() }
        }
    }
}

// MARK: - 主 View
struct ContentView: View {
    @ObservedObject var state: JanabiState
    let screenSize: CGSize

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // 透明背景，但要吃點擊穿透
            Color.clear

            // 單字卡（在 Janabi 面對的一側，與 Janabi 同高）
            if state.showQuestion {
                let cardX = cardLeftX(
                    janabiX: state.x,
                    facingLeft: state.facingLeft,
                    containerWidth: screenSize.width
                )
                VocabCard(state: state)
                    .offset(x: cardX, y: -5)
                    .transition(.opacity.combined(with: .offset(y: 4)))
            }

            // Janabi（陰影貼著 dock 頂）
            PixelJanabiView(state: state)
                .offset(x: state.x - 50, y: 0)
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: state.showQuestion)
        .onAppear {
            state.start(screenWidth: screenSize.width)
        }
    }
}

// MARK: - AppDelegate：建立透明置頂視窗，貼在 dock 上方
@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    let state = JanabiState()
    var passthroughTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.frame
        let visibleFrame = screen.visibleFrame

        // 視窗高度：320（Janabi + 單字卡的空間）
        // 寬度：全螢幕
        // Y 位置：剛好在 dock 上方（用 visibleFrame.minY）
        let windowHeight: CGFloat = 320
        let windowRect = NSRect(
            x: screenFrame.minX,
            y: visibleFrame.minY,
            width: screenFrame.width,
            height: windowHeight
        )

        window = NSWindow(
            contentRect: windowRect,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .floating  // 永遠在最上層
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        window.ignoresMouseEvents = true  // 預設穿透，滑鼠移到 Janabi/卡片上才切成可點
        window.isMovable = false

        let hosting = NSHostingView(rootView: ContentView(state: state, screenSize: windowRect.size))
        window.contentView = hosting
        window.orderFrontRegardless()

        // 每 50ms 根據滑鼠位置切 ignoresMouseEvents，讓下面的 app 可以正常點
        passthroughTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in self.updatePassthrough() }
        }
    }

    private func updatePassthrough() {
        let mouseLoc = NSEvent.mouseLocation
        let windowFrame = window.frame

        guard windowFrame.contains(mouseLoc) else {
            setIgnores(true)
            return
        }

        let localX = mouseLoc.x - windowFrame.minX
        let localY = mouseLoc.y - windowFrame.minY

        // Janabi hitbox：以 state.x 為中心、寬 100、高 70，貼著 window 底
        let janabiRect = CGRect(x: state.x - 50, y: 0, width: 100, height: 70)
        var hit = janabiRect.contains(CGPoint(x: localX, y: localY))

        // 卡片 hitbox（對應 ContentView 的 offset，必須與 cardLeftX 同步）
        if state.showQuestion {
            let cardX = cardLeftX(
                janabiX: state.x,
                facingLeft: state.facingLeft,
                containerWidth: windowFrame.width
            )
            let cardRect = CGRect(x: cardX, y: 5, width: cardWidth, height: 220)
            if cardRect.contains(CGPoint(x: localX, y: localY)) {
                hit = true
            }
        }

        setIgnores(!hit)
    }

    private func setIgnores(_ value: Bool) {
        if window.ignoresMouseEvents != value {
            window.ignoresMouseEvents = value
        }
    }
}

// MARK: - 啟動
MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)  // 不要出現在 dock 本身
    app.run()
}
