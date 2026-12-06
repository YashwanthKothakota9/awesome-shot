import SwiftUI

/// Black shape that grows out of the MacBook notch, with little "ears" at the top corners.
struct NotchShape: Shape {
    var topRadius: CGFloat
    var bottomRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topRadius, bottomRadius) }
        set { topRadius = newValue.first; bottomRadius = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        let tr = min(topRadius, w / 4)
        let br = min(bottomRadius, h / 2, (w - 2 * tr) / 2)
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 0))
        p.addQuadCurve(to: CGPoint(x: tr, y: tr), control: CGPoint(x: tr, y: 0))
        p.addLine(to: CGPoint(x: tr, y: h - br))
        p.addQuadCurve(to: CGPoint(x: tr + br, y: h), control: CGPoint(x: tr, y: h))
        p.addLine(to: CGPoint(x: w - tr - br, y: h))
        p.addQuadCurve(to: CGPoint(x: w - tr, y: h - br), control: CGPoint(x: w - tr, y: h))
        p.addLine(to: CGPoint(x: w - tr, y: tr))
        p.addQuadCurve(to: CGPoint(x: w, y: 0), control: CGPoint(x: w - tr, y: 0))
        p.closeSubpath()
        return p
    }
}

/// Colours for the island in dark and light mode.
struct IslandPalette {
    let island: Color
    let primary: Color
    let secondary: Color
    let control: Color      // subtle fill for icon buttons / field
    let hairline: Color
    let shadow: Color

    static let dark = IslandPalette(island: .black, primary: .white, secondary: .white.opacity(0.5),
                                    control: .white.opacity(0.09), hairline: .white.opacity(0.12), shadow: .black.opacity(0.5))
    static let light = IslandPalette(island: Color(white: 0.985), primary: Color(white: 0.1), secondary: Color(white: 0.1).opacity(0.45),
                                     control: Color.black.opacity(0.055), hairline: Color.black.opacity(0.08), shadow: .black.opacity(0.22))
}

struct BannerView: View {
    let controller: BannerController
    @EnvironmentObject var model: BannerModel
    @FocusState private var nameFocused: Bool
    @State private var thumbHover = false

    static let accent = LinearGradient(colors: [Color(red: 0.50, green: 0.36, blue: 1.0), Color(red: 0.20, green: 0.55, blue: 1.0)],
                                       startPoint: .leading, endPoint: .trailing)

    private var palette: IslandPalette { model.systemIsDark ? .dark : .light }

    /// Height of the top row that sits level with the notch.
    private var headerHeight: CGFloat { model.hasNotch ? model.notchHeight : 30 }
    private var fullHeight: CGFloat { headerHeight + 132 }

    /// Large preview size that keeps the screenshot's aspect ratio.
    private var previewSize: CGSize {
        let maxW: CGFloat = 820, maxH: CGFloat = 520
        guard let img = model.thumbnail, img.size.width > 0, img.size.height > 0 else { return CGSize(width: maxW, height: maxH) }
        let ratio = img.size.width / img.size.height
        var w = maxW, h = maxW / ratio
        if h > maxH { h = maxH; w = maxH * ratio }
        return CGSize(width: max(w, 360), height: h)
    }

    private var shapeWidth: CGFloat {
        switch model.phase {
        case .hidden: return model.hasNotch ? model.notchWidth : 120
        case .result: return (model.hasNotch ? model.notchWidth : 0) + 240
        case .header, .full: return BannerController.expandedWidth
        case .preview: return previewSize.width + 28
        }
    }
    private var shapeHeight: CGFloat {
        switch model.phase {
        case .hidden: return model.hasNotch ? model.notchHeight : 0
        case .header, .result: return headerHeight
        case .full: return fullHeight
        case .preview: return headerHeight + previewSize.height + 18
        }
    }

    var body: some View {
        let shape = NotchShape(topRadius: model.phase == .hidden ? 0 : 12,
                               bottomRadius: (model.phase == .full || model.phase == .preview) ? 32 : (model.phase == .hidden ? 8 : 18))
        let earPadding: CGFloat = model.phase == .hidden ? 0 : 24
        let layoutWidth = max(shapeWidth, BannerController.expandedWidth) + 24

        ZStack(alignment: .top) {
            palette.island
            VStack(spacing: 0) {
                Group {
                    if model.phase == .result, let result = model.result {
                        resultRow(result)
                    } else {
                        header
                    }
                }
                .frame(width: shapeWidth - 8, height: headerHeight)
                .opacity(model.phase == .hidden ? 0 : 1)

                ZStack(alignment: .top) {
                    content
                        .frame(width: BannerController.expandedWidth - 40)
                        .padding(.top, 12)
                        .opacity(model.phase == .full ? 1 : 0)
                        .blur(radius: model.phase == .full ? 0 : 8)
                        .scaleEffect(model.phase == .full ? 1 : 0.95, anchor: .top)
                        .allowsHitTesting(model.phase == .full)
                    if model.phase == .preview { preview.transition(.opacity.combined(with: .scale(scale: 0.6, anchor: .topLeading))) }
                }
            }
            .frame(width: layoutWidth, alignment: .top)
        }
        .frame(width: shapeWidth + earPadding, height: shapeHeight, alignment: .top)
        .clipShape(shape)
        .background(
            shape
                .fill(palette.island)
                .shadow(color: model.systemIsDark ? Color(red: 0.4, green: 0.3, blue: 1).opacity(isOpen ? 0.3 : 0) : .clear, radius: 24, y: 6)
                .shadow(color: palette.shadow.opacity(isOpen ? 1 : 0), radius: 22, y: 12)
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, model.systemIsDark ? .dark : .light)
        .onChange(of: model.phase) { _, phase in
            if phase == .full {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { nameFocused = true }
            }
        }
    }

    private var isOpen: Bool { model.phase == .full || model.phase == .preview }

    /// Row level with the notch: badge on the left of the notch, close on the right.
    private var header: some View {
        HStack(spacing: 6) {
            Image(systemName: "camera.aperture")
                .foregroundStyle(Self.accent)
                .symbolEffect(.bounce, value: model.phase == .header)
            Text(model.phase == .preview ? "Preview" : "Screenshot")
                .foregroundStyle(palette.primary)
                .contentTransition(.opacity)
            if model.queuedCount > 0 {
                Text("+\(model.queuedCount)")
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .background(Capsule().fill(palette.control))
                    .foregroundStyle(palette.secondary)
            }
            Spacer(minLength: model.hasNotch ? model.notchWidth + 20 : 20)
            Button { controller.keepOriginal() } label: {
                Image(systemName: model.phase == .preview ? "arrow.down.right.and.arrow.up.left" : "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .frame(width: 20, height: 20)
                    .background(Circle().fill(palette.control))
                    .foregroundStyle(palette.secondary)
            }
            .buttonStyle(PressableStyle())
            .help(model.phase == .preview ? "Back (esc)" : "Skip, keep as is (esc)")
        }
        .font(.system(size: 12, weight: .semibold))
        .padding(.horizontal, 14)
    }

    private func resultRow(_ result: BannerResult) -> some View {
        HStack(spacing: 6) {
            Image(systemName: result.symbol)
                .foregroundStyle(result.tint)
                .symbolEffect(.bounce, value: model.phase == .result)
            Text(result.title).foregroundStyle(palette.primary)
            Spacer(minLength: model.hasNotch ? model.notchWidth + 16 : 16)
            Text(result.detail)
                .foregroundStyle(palette.secondary)
                .lineLimit(1)
        }
        .font(.system(size: 12, weight: .semibold))
        .padding(.horizontal, 14)
        .transition(.opacity)
    }

    // MARK: - Main content

    private var content: some View {
        HStack(alignment: .top, spacing: 16) {
            thumbnail

            VStack(alignment: .leading, spacing: 0) {
                nameField
                Rectangle()
                    .fill(nameFocused ? AnyShapeStyle(Self.accent) : AnyShapeStyle(palette.hairline))
                    .frame(height: nameFocused ? 1.5 : 1)
                    .animation(.easeOut(duration: 0.2), value: nameFocused)
                    .padding(.top, 6)
                folderMenu
                    .padding(.top, 10)
                Spacer(minLength: 10)
                HStack(spacing: 8) {
                    iconButton(symbol: model.copyToClipboard ? "doc.on.doc.fill" : "doc.on.doc",
                               tint: model.copyToClipboard ? .green : nil,
                               help: model.copyToClipboard ? "Will copy to clipboard" : "Don't copy to clipboard") {
                        withAnimation(.spring(duration: 0.25, bounce: 0.4)) { model.copyToClipboard.toggle() }
                        model.userInteracted()
                    }
                    iconButton(symbol: "trash", tint: nil, hoverTint: .red, help: "Move to Bin") { controller.trash() }
                    Spacer(minLength: 0)
                    Button { controller.save() } label: {
                        Text("Save")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 22).frame(height: 30)
                            .background(Capsule().fill(Self.accent))
                            .shadow(color: Color.purple.opacity(0.35), radius: 8, y: 3)
                    }
                    .buttonStyle(PressableStyle())
                    .keyboardShortcut(.defaultAction)
                    .help("Save (↩)")
                }
            }
            .frame(height: 96)
        }
        .overlay(alignment: .bottom) {
            if let error = model.errorMessage {
                Text(error).font(.system(size: 11)).foregroundStyle(.red).lineLimit(1).offset(y: 16)
            }
        }
        .background(alignment: .bottom) { countdownBar.offset(y: 14) }
        .background { Button("") { controller.keepOriginal() }.keyboardShortcut(.cancelAction).opacity(0) }
        .onHover { if $0 { model.userInteracted() } }
    }

    private var thumbnail: some View {
        Group {
            if let image = model.thumbnail {
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
            } else {
                palette.control
            }
        }
        .frame(width: 148, height: 96)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(palette.hairline, lineWidth: 1))
        .overlay {
            Image(systemName: "arrow.up.left.and.arrow.down.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(Circle().fill(.black.opacity(0.55)))
                .opacity(thumbHover ? 1 : 0)
                .scaleEffect(thumbHover ? 1 : 0.6)
        }
        .scaleEffect(thumbHover ? 1.03 : 1)
        .shadow(color: .black.opacity(model.systemIsDark ? 0.5 : 0.15), radius: thumbHover ? 10 : 5, y: 3)
        .animation(.spring(duration: 0.3, bounce: 0.4), value: thumbHover)
        .onHover { thumbHover = $0 }
        .onTapGesture { controller.togglePreview() }
        .onDrag {
            model.userInteracted()
            return NSItemProvider(contentsOf: model.url) ?? NSItemProvider()
        }
        .help("Click to preview · drag into any app\n\(model.infoText)")
    }

    private var nameField: some View {
        HStack(spacing: 6) {
            TextField("Name it…", text: $model.name)
                .textFieldStyle(.plain)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(palette.primary)
                .focused($nameFocused)
                .onSubmit { controller.save() }
                .onChange(of: model.name) { _, _ in if nameFocused { model.userInteracted() } }
                .onKeyPress { _ in model.nameEdited = true; return .ignored }
                .contentTransition(.opacity)
            Menu {
                Section(NameSuggester.aiAvailable ? "Suggested by Apple Intelligence" : "Suggested from screenshot text") {
                    ForEach(model.suggestions, id: \.self) { s in
                        Button(s) { model.name = s; model.userInteracted() }
                    }
                }
            } label: {
                Image(systemName: "sparkles")
                    .foregroundStyle(Self.accent)
                    .symbolEffect(.pulse, options: .repeating, isActive: model.isNaming)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help(model.isNaming ? "Reading your screenshot to suggest a name…" : "More name suggestions")
        }
    }

    /// Quiet "📁 Desktop ⌄" destination picker.
    private var folderMenu: some View {
        Menu {
            ForEach(model.quickFolders, id: \.self) { folder in
                Button {
                    controller.selectFolder(folder)
                } label: {
                    if folder.standardizedFileURL == model.folder.standardizedFileURL {
                        Label(folder.lastPathComponent, systemImage: "checkmark")
                    } else {
                        Text(folder.lastPathComponent)
                    }
                }
            }
            Divider()
            Button("Choose Folder…") { controller.chooseFolder() }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "folder.fill").foregroundStyle(Self.accent)
                Text(model.folder.lastPathComponent).foregroundStyle(palette.primary.opacity(0.8))
                Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold)).foregroundStyle(palette.secondary)
            }
            .font(.system(size: 12, weight: .medium))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(model.folder.path)
    }

    private func iconButton(symbol: String, tint: Color?, hoverTint: Color? = nil, help: String, action: @escaping () -> Void) -> some View {
        IconButton(symbol: symbol, tint: tint, hoverTint: hoverTint, palette: palette, action: action)
            .help(help)
    }

    private var countdownBar: some View {
        GeometryReader { geo in
            Capsule()
                .fill(Self.accent)
                .frame(width: geo.size.width * model.progress, height: 2)
                .opacity(model.timerActive ? 0.5 : 0)
        }
        .frame(height: 2)
        .animation(.easeOut(duration: 0.3), value: model.timerActive)
    }

    // MARK: - Big preview

    private var preview: some View {
        Group {
            if let image = model.fullImage ?? model.thumbnail {
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fit)
            } else {
                palette.control
            }
        }
        .frame(width: previewSize.width, height: previewSize.height)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(alignment: .bottom) {
            Text(model.infoText)
                .font(.system(size: 11, weight: .medium).monospacedDigit())
                .foregroundStyle(.white)
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(Capsule().fill(.black.opacity(0.55)))
                .padding(10)
        }
        .padding(.top, 4)
        .onTapGesture { controller.togglePreview() }
        .help("Click or press esc to go back")
    }
}

/// Round icon button with optional active / hover tint.
struct IconButton: View {
    let symbol: String
    let tint: Color?
    let hoverTint: Color?
    let palette: IslandPalette
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        let colour = tint ?? (hover ? hoverTint : nil)
        Button(action: action) {
            Image(systemName: hover && hoverTint != nil ? symbol + ".fill" : symbol)
                .font(.system(size: 13, weight: .semibold))
                .contentTransition(.symbolEffect(.replace))
                .foregroundStyle(colour ?? palette.secondary)
                .frame(width: 32, height: 30)
                .background(Capsule().fill(colour?.opacity(0.16) ?? palette.control))
        }
        .buttonStyle(PressableStyle())
        .onHover { h in withAnimation(.easeOut(duration: 0.15)) { hover = h } }
    }
}

/// Buttons that squish slightly when pressed.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .brightness(configuration.isPressed ? -0.08 : 0)
            .animation(.spring(duration: 0.2, bounce: 0.5), value: configuration.isPressed)
            .contentShape(Rectangle())
    }
}
