import SwiftUI

struct MenuBarView: View {
    @ObservedObject var viewModel: AppViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGFloat = 0
    @State private var pressing = false
    @State private var powerHovered = false
    @State private var settingsHovered = false
    @State private var showingSettings = false
    @State private var hoveredMode: DisplayMode?

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            VStack(spacing: 4) {
                ForEach(DisplayMode.allCases, id: \.self) { mode in
                    Button { viewModel.switchTo(mode) } label: {
                        Image(systemName: mode.iconName)
                            .resizable().scaledToFit().frame(width: 24, height: 20)
                            .frame(width: 72, height: 38)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PowerButtonStyle(hovered: !pressing && hoveredMode == mode, reduceMotion: reduceMotion))
                    .onHover { hoveredMode = $0 ? mode : (hoveredMode == mode ? nil : hoveredMode) }
                    .disabled(viewModel.isSwitching)
                    .help(mode.title)
                    .accessibilityLabel(mode.title)
                    .accessibilityAddTraits(viewModel.currentMode == mode ? .isSelected : [])
                }
            }
            .background(alignment: .top) {
                if let mode = viewModel.currentMode {
                    GlassSelection()
                        .frame(width: 72, height: 38)
                        .scaleEffect(x: pressing && !reduceMotion ? 1.05 : 1,
                                     y: pressing && !reduceMotion ? 1.08 : 1)
                        .offset(y: (mode == .laptop ? 0 : 42) + dragOffset)
                        .allowsHitTesting(false)
                }
            }
            .simultaneousGesture(DragGesture(minimumDistance: 3)
                .onChanged { value in
                    guard !viewModel.isSwitching, viewModel.currentMode != nil else { return }
                    pressing = true
                    let direction: CGFloat = viewModel.currentMode == .laptop ? 1 : -1
                    dragOffset = min(42, max(0, value.translation.height * direction)) * direction
                }
                .onEnded { value in
                    let shouldSwitch = abs(dragOffset) > 21
                    if shouldSwitch, let mode = viewModel.currentMode {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.82)) {
                            dragOffset = mode == .laptop ? 42 : -42
                            pressing = false
                        }
                        viewModel.switchTo(mode == .laptop ? .externalDisplay : .laptop)
                    } else {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.82)) {
                            pressing = false
                            dragOffset = 0
                        }
                    }
                })
            Rectangle().fill(.white.opacity(0.25)).frame(height: 0.5)
                .overlay(Rectangle().fill(.white.opacity(0.08)).offset(y: 1))
            HStack(spacing: 2) {
                Button { showingSettings.toggle() } label: {
                    Image(systemName: "gearshape").font(.system(size: 12, weight: .medium))
                        .frame(width: 26, height: 22).contentShape(Rectangle())
                }
                .buttonStyle(PowerButtonStyle(hovered: settingsHovered, reduceMotion: reduceMotion))
                .onHover { settingsHovered = $0 }
                .help("Settings").accessibilityLabel("Settings")
                .popover(isPresented: $showingSettings, arrowEdge: .trailing) {
                    ModeSettingsView(viewModel: viewModel, initialMode: viewModel.currentMode ?? .laptop)
                }
                Spacer(minLength: 0)
                Button { viewModel.quitApp() } label: {
                    Image(systemName: "power").font(.system(size: 12, weight: .medium))
                        .frame(width: 26, height: 22).contentShape(Rectangle())
                }
                .buttonStyle(PowerButtonStyle(hovered: powerHovered, reduceMotion: reduceMotion))
                .onHover { powerHovered = $0 }
                .help("Quit").accessibilityLabel("Quit")
            }

        }
        .frame(width: 72)
        .padding(8)
        .fixedSize()
        .animation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.72), value: viewModel.currentMode)
        .onAppear { viewModel.refreshSystemState() }
        .onChange(of: viewModel.isSwitching) { switching in
            if !switching { dragOffset = 0 }
        }
        .alert("Unable to switch mode", isPresented: Binding(
            get: { !viewModel.errorMessage.isEmpty },
            set: { if !$0 { viewModel.errorMessage = "" } }
        )) { Button("OK", role: .cancel) { viewModel.errorMessage = "" } }
        message: { Text(viewModel.errorMessage) }
    }
}

private struct GlassSelection: View {
    var body: some View {
        if #available(macOS 26.0, *) {
            RoundedRectangle(cornerRadius: 14).fill(.clear)
                .glassEffect(.clear.interactive(), in: .rect(cornerRadius: 14))
        } else {
            RoundedRectangle(cornerRadius: 14).fill(.ultraThinMaterial)
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.white.opacity(0.25)))
        }
    }
}

private struct PowerButtonStyle: ButtonStyle {
    let hovered: Bool
    let reduceMotion: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(.white.opacity(configuration.isPressed ? 0.22 : (hovered ? 0.12 : 0)))
            )
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.88 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: hovered)
    }
}

private struct ModeSettingsView: View {
    @ObservedObject var viewModel: AppViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var selectedMode: DisplayMode
    @State private var battery: Int
    @State private var adapter: Int
    @State private var screensaver: Int
    private let times = [0, 1, 2, 5, 10, 15, 20, 30, 45, 60, 120, 180]

    init(viewModel: AppViewModel, initialMode: DisplayMode) {
        self.viewModel = viewModel
        let settings = ModeSettings.load(initialMode)
        _selectedMode = State(initialValue: initialMode)
        _battery = State(initialValue: settings.battery)
        _adapter = State(initialValue: settings.adapter)
        _screensaver = State(initialValue: settings.screensaver)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Picker("Mode", selection: $selectedMode) {
                Image(systemName: "laptopcomputer").accessibilityLabel("Laptop").tag(DisplayMode.laptop)
                Image(systemName: "display").accessibilityLabel("External Display").tag(DisplayMode.externalDisplay)
            }.pickerStyle(.segmented).labelsHidden()
            timePicker("Saver", hint: "Start screen saver", selection: $screensaver)
            timePicker("Batt.", hint: "Turn display off on battery", selection: $battery)
            timePicker("Power", hint: "Turn display off on power adapter", selection: $adapter)
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Save") {
                    viewModel.saveSettings(ModeSettings(battery: battery, adapter: adapter, screensaver: screensaver), for: selectedMode)
                    dismiss()
                }.keyboardShortcut(.defaultAction).disabled(viewModel.isSwitching)
            }
        }
        .padding(12).frame(width: 190)
        .onChange(of: selectedMode) { mode in
            let settings = ModeSettings.load(mode)
            battery = settings.battery; adapter = settings.adapter; screensaver = settings.screensaver
        }
    }
    private func timePicker(_ title: String, hint: String, selection: Binding<Int>) -> some View {
        HStack {
            Text(title).font(.system(size: 12)).help(hint)
            Spacer()
            Picker(title, selection: selection) {
                ForEach(times, id: \.self) { minutes in
                    Text(minutes == 0 ? "Never" : "\(minutes) min").tag(minutes)
                }
            }.labelsHidden().frame(width: 90).help(hint)
        }
    }
}
