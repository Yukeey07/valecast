import SwiftUI

/// React owns the values; every edit dispatches back and the re-render draws it.
struct ExtensionFormView: View {
    private var form: ExtensionFormMetrics { ExtensionFormMetrics(scale: metrics.scale) }
    @Environment(\.metrics) private var metrics
    let screen: ExtensionScreen
    let assetsPath: String?
    /// The focused field, as the flat index the palette navigates with.
    let selection: Int
    let scroll: ScrollIntent
    let onSelect: (Int) -> Void
    let onChange: (RenderNode, Any) -> Void
    let onSubmit: () -> Void
    /// Told when a control owns the keyboard, so a bare backspace edits instead of backing out.
    @Environment(PaletteState.self) private var palette
    @Environment(\.isDarkAppearance) private var isDark
    @FocusState private var focused: Int?

    /// The main column narrows while a sidebar takes the left of the panel.
    private var mainColumnWidth: CGFloat {
        screen.sidebar.isEmpty
            ? metrics.size.panelWidth
            : metrics.size.panelWidth - form.sidebarWidth - metrics.spacing.md
    }

    private var labelWidth: CGFloat {
        form.labelWidth(for: mainColumnWidth, gap: metrics.spacing.md)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let strip = screen.tabStrip {
                tabStripView(strip)
            }
            formScroll
        }
    }

    /// The fields, with the palette's focus, scroll and selection rules.
    private var formScroll: some View {
        HStack(alignment: .top, spacing: 0) {
            if screen.sidebar.isEmpty {
                scrollingFields
            } else {
                scrollingFields.frame(width: mainColumnWidth)
                // The hairline stands between the columns rather than riding one, and spans the
                // form, so it can never fall short of either.
                Rectangle()
                    .fill(Theme.Colors.separator)
                    .frame(width: 1)
                    .frame(maxHeight: .infinity)
                sidebarColumn
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, form.formVerticalPadding)
        // Behind the fields, so a press on bare form closes an open list as a menu's does.
        .background {
            Color.clear.contentShape(Rectangle())
                .onTapGesture { palette.dismissControlList() }
                .onRightClick { palette.dismissControlList() }
        }
    }

    /// The one scrolling part of a form. A sidebar sits outside it, so its facts stay put while a
    /// long checklist moves under them.
    private var scrollingFields: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: rowPitch) {
                    ForEach(Array(screen.groups.enumerated()), id: \.element.id) { entry in
                        groupView(entry.element, isFirst: entry.offset == 0)
                    }
                }
                .padding(.leading, screen.sidebar.isEmpty ? 0 : form.mainColumnInset)
                .padding(.trailing, screen.sidebar.isEmpty ? 0 : metrics.spacing.md)
                // The first and last rows clear the fades instead of resting inside them.
                .padding(.top, form.scrollFadeClearance)
                .padding(.bottom, form.scrollFadeClearance)
                // Centred as a block; the label column and controls keep their own widths.
                .frame(maxWidth: .infinity)
                .hideNativeScrollers()
                .scrollOriginAnchor()
            }
            // A strip form's header is the strip, not the palette's bar, so its top band is only the
            // dissolve's own overshoot: content still ghosts as it passes under, and the first row —
            // held clear by the padding above — never sits inside it.
            .edgeDissolve(.all, topBand: screen.tabStrip == nil ? nil : form.scrollFadeOvershoot)
            .thinScrollbar()
            .scrollFollowsSelection(
                scroll, row: focusedRowID, atOrigin: selection == 0, proxy: proxy)
        }
        // A form arrives with whatever row the screen before it left behind, so it states its own.
        .onAppear { focus(screen.autoFocusedField) }
        .onDisappear { palette.noteEditingField(false) }
        // The palette moves the selection with ↑/↓ and ⇥; focus follows it, and a click leads it.
        .onChange(of: selection) { focus(selection) }
        .onChange(of: focused) { _, field in
            palette.noteEditingField(field != nil)
            if let field, field != selection { onSelect(field) }
        }
    }

    private func focus(_ index: Int) {
        guard screen.items.indices.contains(index) else { return }
        focused = index
        if index != selection { onSelect(index) }
    }

    private var focusedRowID: String? {
        screen.items.indices.contains(selection) ? screen.items[selection].id : nil
    }

    @ViewBuilder
    private func row(_ field: RenderNode) -> some View {
        if let item = screen.focusItem(for: field) {
            fieldView(field, index: item.index)
                .id(item.id)
                .selectionFrame(item.index == selection)
        } else {
            fieldView(field, index: nil)
        }
    }

    /// One section of the main column: its header over its fields, loose fields as they come.
    @ViewBuilder
    private func groupView(_ group: ExtensionFormGroup, isFirst: Bool) -> some View {
        VStack(alignment: .leading, spacing: rowPitch) {
            if let title = group.title, !title.isEmpty {
                VStack(alignment: .leading, spacing: metrics.spacing.sm) {
                    if !isFirst {
                        // A hairline as well as air: two sections read apart, not stacked.
                        Rectangle()
                            .fill(Theme.Colors.separator)
                            .frame(maxWidth: .infinity, minHeight: 1, maxHeight: 1)
                    }
                    HStack(spacing: metrics.spacing.sm) {
                        if let icon = group.icon, !icon.isEmpty,
                            let resolved = ExtensionImage.sectionIcon(
                                .string(icon), assetsPath: assetsPath, isDark: isDark)
                        {
                            ExtensionIconView(resolved: resolved, size: form.sectionIconSize)
                        }
                        VStack(alignment: .leading, spacing: metrics.spacing.xxs) {
                            Text(title)
                                .font(metrics.typography.rowTitle)
                                .fontWeight(.semibold)
                                .foregroundStyle(Theme.Colors.textPrimary)
                            if let subtitle = group.subtitle, !subtitle.isEmpty {
                                Text(subtitle)
                                    .font(metrics.typography.rowTrailing)
                                    .foregroundStyle(Theme.Colors.textSecondary)
                            }
                        }
                    }
                }
                .padding(.top, form.sectionTopSpacing)
            }
            ForEach(group.fields) { field in
                row(field)
            }
        }
    }

    /// A sidebar form's column is a checklist, so it reads tighter than a labelled form's rows.
    private var rowPitch: CGFloat {
        screen.sidebar.isEmpty ? form.rowSpacing : form.checklistRowSpacing
    }

    /// The tab strip: a pill per tab, the open one filled, a hairline under the row.
    @ViewBuilder
    private func tabStripView(_ strip: ExtensionTabStrip) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: metrics.spacing.xxs) {
                ForEach(strip.tabs) { tab in
                    tabPill(tab, isOpen: tab.key == strip.open, strip: strip)
                }
            }
            .padding(.horizontal, screen.sidebar.isEmpty ? 0 : form.mainColumnInset)
            .padding(.vertical, metrics.spacing.sm)
        }
        .hideNativeScrollers()
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.Colors.separator)
                .frame(height: 1)
        }
    }

    /// One tab: its icon and title, the open one filled. A click reports through the strip's own
    /// handler, so the extension decides what an open tab renders — the same slot a field uses.
    private func tabPill(
        _ tab: ExtensionTabStrip.Tab, isOpen: Bool, strip: ExtensionTabStrip
    ) -> some View {
        HStack(spacing: metrics.spacing.xs) {
            if let icon = tab.icon, !icon.isEmpty,
                let resolved = ExtensionImage.sectionIcon(
                    .string(icon), assetsPath: assetsPath, isDark: isDark)
            {
                ExtensionIconView(resolved: resolved, size: form.tabIconSize)
            }
            if let title = tab.title, !title.isEmpty {
                Text(title)
                    .font(metrics.typography.rowTitle)
                    .fontWeight(isOpen ? .semibold : .regular)
                    .foregroundStyle(isOpen ? Theme.Colors.textPrimary : Theme.Colors.textSecondary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, metrics.spacing.sm)
        .padding(.vertical, metrics.spacing.xs)
        .background {
            if isOpen {
                RoundedRectangle(cornerRadius: metrics.radius.row, style: .continuous)
                    .fill(ExtensionColors.fieldFill)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { onChange(strip.node, tab.key) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(tab.title ?? ""))
        .accessibilityAddTraits(isOpen ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { onChange(strip.node, tab.key) }
    }

    /// `index` is nil for a field nothing lands on — a separator, a description, an accessory.
    @ViewBuilder
    private func fieldView(_ field: RenderNode, index: Int?) -> some View {
        switch field.type {
        case "Form.Separator":
            Rectangle()
                .fill(Theme.Colors.separator)
                .frame(maxWidth: .infinity, minHeight: 1, maxHeight: 1)
                .padding(.vertical, form.separatorSpacing)

        case "Form.Description":
            if !screen.sidebar.isEmpty, field.string("title") == nil {
                // Flush left with the checklist, not in a control's slot.
                descriptionText(field)
            } else {
                labelled(field, showTitle: field.string("title") != nil) {
                    descriptionText(field)
                }
            }

        case "Form.Checkbox":
            if !screen.sidebar.isEmpty, field.string("title") == nil {
                // A checklist item with no title keeps the whole column for its label.
                controlView(field, index: index, width: mainColumnWidth - metrics.spacing.md)
            } else {
                labelled(field, showTitle: field.string("title") != nil) {
                    controlView(field, index: index)
                }
            }

        case "Form.LinkAccessory":
            EmptyView()

        default:
            labelled(field) {
                controlView(field, index: index)
            }
        }
    }

    /// The one text a description draws, whether it sits beside a label or alone.
    @ViewBuilder
    private func descriptionText(_ field: RenderNode) -> some View {
        Text(field.string("text") ?? "")
            .font(metrics.typography.rowTrailing)
            .foregroundStyle(.secondary)
            .textSelection(.enabled)
            // Bare text still takes a control's height, so its label sits level.
            .padding(.vertical, form.verticalInset)
            .frame(minHeight: form.controlHeight, alignment: .leading)
    }

    /// One control's view, wherever it is drawn — the sidebar asks for its own width.
    @ViewBuilder
    private func controlView(_ field: RenderNode, index: Int?, width: CGFloat? = nil) -> some View {
        switch field.type {
        case "Form.TextField", "Form.PasswordField":
            ExtensionTextField(
                node: field, secure: field.type == "Form.PasswordField", index: index,
                focus: $focused, onChange: onChange, onSubmit: onSubmit, width: width)

        case "Form.TextArea":
            ExtensionTextArea(
                node: field, index: index, focus: $focused, onChange: onChange,
                onSubmit: onSubmit, width: width)

        case "Form.Checkbox":
            ExtensionCheckbox(
                node: field, index: index, focus: $focused, onChange: onChange,
                onSubmit: onSubmit, width: width)

        case "Form.Dropdown":
            ExtensionPickerField(
                items: ExtensionPickerItem.items(in: field),
                chosen: [field.string("value") ?? ""].filter { !$0.isEmpty },
                placeholder: field.string("placeholder") ?? String(localized: "Select…"),
                title: field.string("title") ?? String(localized: "Dropdown"),
                info: field.string("info"),
                error: field.string("error"),
                assetsPath: assetsPath,
                allowsMultipleSelection: false,
                index: index, focus: $focused,
                onChange: { onChange(field, $0.first ?? "") }, onSubmit: onSubmit, width: width)

        case "Form.TagPicker":
            ExtensionPickerField(
                items: ExtensionPickerItem.items(in: field),
                chosen: field.array("value").compactMap(\.stringValue),
                placeholder: field.string("placeholder") ?? String(localized: "Select…"),
                title: field.string("title") ?? String(localized: "Tags"),
                info: field.string("info"),
                error: field.string("error"),
                assetsPath: assetsPath,
                allowsMultipleSelection: true,
                index: index, focus: $focused,
                onChange: { onChange(field, $0) }, onSubmit: onSubmit, width: width)

        case "Form.DatePicker":
            ExtensionDateField(
                node: field, index: index, focus: $focused, onChange: onChange,
                onSubmit: onSubmit, width: width)

        case "Form.FilePicker":
            ExtensionFilePicker(
                node: field, index: index, focus: $focused, onChange: onChange,
                onSubmit: onSubmit, width: width)

        default:
            Text("\(field.type) isn't supported yet")
                .font(metrics.typography.rowTrailing)
                .foregroundStyle(.secondary)
        }
    }

    /// The sidebar: its own controls and facts, one column right of the fields.
    private var sidebarColumn: some View {
        VStack(alignment: .leading, spacing: form.rowSpacing) {
            ForEach(screen.sidebar) { field in
                sidebarRow(field)
            }
        }
        .padding(.horizontal, form.sidebarInset)
        .frame(width: form.sidebarWidth, alignment: .topLeading)
    }

    @ViewBuilder
    private func sidebarRow(_ field: RenderNode) -> some View {
        if let item = screen.focusItem(for: field) {
            sidebarFieldView(field, index: item.index)
                .id(item.id)
                .selectionFrame(item.index == selection)
        } else {
            sidebarFieldView(field, index: nil)
        }
    }

    /// A sidebar row stacks its title over the control: the column is too narrow for a label.
    @ViewBuilder
    private func sidebarFieldView(_ field: RenderNode, index: Int?) -> some View {
        switch field.type {
        case "Form.Separator":
            Rectangle()
                .fill(Theme.Colors.separator)
                .frame(maxWidth: .infinity, minHeight: 1, maxHeight: 1)
                .padding(.vertical, form.separatorSpacing)

        case "Form.LinkAccessory":
            EmptyView()

        case "Form.Description":
            sidebarStack(field) {
                Text(field.string("text") ?? "")
                    .font(metrics.typography.rowTrailing)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }

        default:
            sidebarStack(field) {
                controlView(field, index: index, width: form.sidebarControlWidth)
            }
        }
    }

    /// A sidebar field's title, content, and any error under both.
    @ViewBuilder
    private func sidebarStack<Content: View>(
        _ field: RenderNode, @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: metrics.spacing.xs) {
            if let title = field.string("title"), !title.isEmpty {
                Text(title)
                    .font(metrics.typography.rowTrailing)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            content()
            if let error = field.string("error"), !error.isEmpty {
                Text(error)
                    .font(metrics.typography.rowTrailing)
                    .foregroundStyle(.red)
            }
        }
        .frame(width: form.sidebarControlWidth, alignment: .leading)
    }

    /// Labels sit left of controls without moving the control away from the palette centre.
    @ViewBuilder
    private func labelled<Content: View>(
        _ field: RenderNode, showTitle: Bool = true, @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(alignment: .top, spacing: metrics.spacing.md) {
            HStack(spacing: metrics.spacing.xxs) {
                Spacer(minLength: 0)
                Text(showTitle ? (field.string("title") ?? "") : "")
                    .font(metrics.typography.rowTrailing)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .multilineTextAlignment(.trailing)
                if let info = field.string("info"), !info.isEmpty {
                    Image(systemName: "info.circle")
                        .font(metrics.typography.disclosure)
                        .foregroundStyle(Theme.Colors.textTertiary)
                        .help(info)
                        // The control carries this text as its hint, so the glyph is decoration.
                        .accessibilityHidden(true)
                }
            }
            .frame(width: labelWidth, alignment: .trailing)
            // Centred on a control's height but free to grow, so a long label wraps.
            .frame(minHeight: form.controlHeight)

            VStack(alignment: .leading, spacing: metrics.spacing.xs) {
                content()
                if let error = field.string("error"), !error.isEmpty {
                    Text(error)
                        .font(metrics.typography.rowTrailing)
                        .foregroundStyle(.red)
                        // Spoken by the control it belongs to, so this text is its echo.
                        .accessibilityHidden(true)
                }
            }
        }
        // Leading, so content narrower than a control can't pull its label towards the centre.
        .frame(
            width: labelWidth + metrics.spacing.md
                + form.controlWidth,
            alignment: .leading
        )
        .frame(maxWidth: .infinity)
        .offset(x: -(labelWidth + metrics.spacing.md) / 2)
    }
}

/// Local state absorbs typing so the caret never jumps; a programmatic reset wins.
private struct ExtensionTextField: View {
    @Environment(\.metrics) private var metrics
    let node: RenderNode
    let secure: Bool
    let index: Int?
    @FocusState.Binding var focus: Int?
    let onChange: (RenderNode, Any) -> Void
    let onSubmit: () -> Void
    var width: CGFloat? = nil
    @State private var text: String = ""
    /// The last edit dispatched, so an echo of an older one cannot overwrite newer typing.
    @State private var sent: String?

    var body: some View {
        Group {
            if secure {
                SecureField("", text: $text, prompt: prompt)
            } else {
                TextField("", text: $text, prompt: prompt)
            }
        }
        .textFieldStyle(.plain)
        .font(metrics.typography.rowTitle)
        .focused($focus, equals: index)
        .extensionFieldChrome(focused: focus == index, width: width)
        .modifier(ExtensionFormKeys(field: .text, onActivate: {}, onSubmit: onSubmit))
        // The visible label is a Text in the row beside it, which the field cannot claim itself.
        .accessibilityLabel(
            Text(node.string("title") ?? node.string("placeholder") ?? String(localized: "Text"))
        )
        .extensionFieldHint(node.string("info"), error: node.string("error"))
        .onAppear { text = node.string("value") ?? "" }
        .onChange(of: node.string("value") ?? "") { _, incoming in
            adopt(incoming)
        }
        .onChange(of: text) { _, outgoing in
            guard outgoing != (node.string("value") ?? "") else { return }
            sent = outgoing
            onChange(node, outgoing)
        }
    }

    /// React answers a render late, so an echo mid-word is older than what was typed since.
    private func adopt(_ incoming: String) {
        if let sent {
            guard incoming == sent else { return }
            self.sent = nil
            return
        }
        if incoming != text { text = incoming }
    }

    private var prompt: Text {
        Text(node.string("placeholder") ?? "").foregroundStyle(Theme.Colors.textTertiary)
    }
}

private struct ExtensionTextArea: View {

    private var form: ExtensionFormMetrics { ExtensionFormMetrics(scale: metrics.scale) }

    @Environment(\.metrics) private var metrics
    let node: RenderNode
    let index: Int?
    @FocusState.Binding var focus: Int?
    let onChange: (RenderNode, Any) -> Void
    let onSubmit: () -> Void
    var width: CGFloat? = nil
    @State private var text: String = ""
    /// The last edit dispatched; see `ExtensionTextField.adopt` for why an echo can be stale.
    @State private var sent: String?

    var body: some View {
        TextEditor(text: $text)
            .font(metrics.typography.rowTitle)
            .scrollContentBackground(.hidden)
            // The text system insets its own line fragments, which the chrome's inset then repeats.
            .padding(.horizontal, -form.textViewGutter)
            .focused($focus, equals: index)
            .extensionFieldChrome(focused: focus == index, multiline: true, width: width)
            .modifier(ExtensionFormKeys(field: .textArea, onActivate: {}, onSubmit: onSubmit))
            .accessibilityLabel(Text(node.string("title") ?? String(localized: "Text area")))
            .extensionFieldHint(node.string("info"), error: node.string("error"))
            .overlay(alignment: .topLeading) {
                if text.isEmpty {
                    Text(node.string("placeholder") ?? "")
                        .font(metrics.typography.rowTitle)
                        .foregroundStyle(Theme.Colors.textTertiary)
                        .padding(.horizontal, form.textInset)
                        .padding(.vertical, form.verticalInset)
                        .allowsHitTesting(false)
                }
            }
            .onAppear { text = node.string("value") ?? "" }
            .onChange(of: node.string("value") ?? "") { _, incoming in
                if let sent {
                    guard incoming == sent else { return }
                    self.sent = nil
                    return
                }
                if incoming != text { text = incoming }
            }
            .onChange(of: text) { _, outgoing in
                guard outgoing != (node.string("value") ?? "") else { return }
                sent = outgoing
                onChange(node, outgoing)
            }
    }
}

/// Its own control, not `Toggle`: a `Toggle` takes focus only under Full Keyboard Access.
private struct ExtensionCheckbox: View {
    private var form: ExtensionFormMetrics { ExtensionFormMetrics(scale: metrics.scale) }
    @Environment(\.metrics) private var metrics
    let node: RenderNode
    let index: Int?
    @FocusState.Binding var focus: Int?
    let onChange: (RenderNode, Any) -> Void
    let onSubmit: () -> Void
    var width: CGFloat? = nil
    @State private var hovered = false

    private var isOn: Bool { node.bool("value") ?? false }

    var body: some View {
        HStack(alignment: .top, spacing: metrics.spacing.sm) {
            box
                // The box rides the first text line rather than the row's centre, so a wrapped
                // label reads as a checklist.
                .padding(.top, form.checkboxFirstLineInset)
            Text(node.string("label") ?? "")
                .font(metrics.typography.rowTitle)
                .foregroundStyle(Theme.Colors.textPrimary)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .frame(width: width ?? form.controlWidth, alignment: .leading)
        .frame(minHeight: form.controlHeight, alignment: .leading)
        .contentShape(Rectangle())
        .focusable()
        .focused($focus, equals: index)
        .focusEffectDisabled()
        .onHover { hovered = $0 }
        .onTapGesture { toggle() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            Text(node.string("label") ?? node.string("title") ?? String(localized: "Checkbox"))
        )
        // A toggle announces what it is and what it holds, not just that it can be pressed.
        .accessibilityAddTraits(isOn ? [.isToggle, .isSelected] : .isToggle)
        .accessibilityValue(Text(isOn ? "On" : "Off"))
        .extensionFieldHint(node.string("info"), error: node.string("error"))
        .accessibilityAction { toggle() }
        .modifier(ExtensionFormKeys(field: .checkbox, onActivate: toggle, onSubmit: onSubmit))
    }

    /// Drawn, not an SF Symbol pair: those differ in weight and jitter as they tick.
    private var box: some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(isOn ? Color.accentColor : ExtensionColors.fieldFill)
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(
                        borderColor, lineWidth: focus == index ? form.focusStrokeWidth : 1)
            )
            .overlay {
                if isOn {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            .frame(
                width: form.checkboxSize,
                height: form.checkboxSize)
    }

    private var borderColor: Color {
        if focus == index { return ExtensionColors.fieldStroke }
        if isOn { return .clear }
        return hovered ? ExtensionColors.fieldStroke : ExtensionColors.checkboxStroke
    }

    /// A click takes focus too, so the keyboard carries on from where the pointer left off.
    private func toggle() {
        focus = index
        onChange(node, !isOn)
    }
}

private struct ExtensionFilePicker: View {

    @Environment(\.metrics) private var metrics
    let node: RenderNode
    let index: Int?
    @FocusState.Binding var focus: Int?
    let onChange: (RenderNode, Any) -> Void
    let onSubmit: () -> Void
    var width: CGFloat? = nil

    private var paths: [String] { node.array("value").compactMap(\.stringValue) }

    private var label: String {
        guard !paths.isEmpty else { return String(localized: "Choose…") }
        return paths.map { ($0 as NSString).lastPathComponent }.joined(separator: ", ")
    }

    var body: some View {
        HStack(spacing: metrics.spacing.sm) {
            Image(systemName: "doc")
                .font(metrics.typography.rowTrailing)
                .foregroundStyle(Theme.Colors.textSecondary)
            Text(label)
                .font(metrics.typography.rowTitle)
                .foregroundStyle(paths.isEmpty ? Theme.Colors.textTertiary : Theme.Colors.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .extensionFieldChrome(focused: focus == index, width: width)
        .contentShape(Rectangle())
        .focusable()
        .focused($focus, equals: index)
        .focusEffectDisabled()
        .onTapGesture { choose() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(node.string("title") ?? String(localized: "File")))
        .accessibilityValue(Text(label))
        .accessibilityAddTraits(.isButton)
        .extensionFieldHint(node.string("info"), error: node.string("error"))
        .accessibilityAction { choose() }
        .modifier(ExtensionFormKeys(field: .filePicker, onActivate: choose, onSubmit: onSubmit))
    }

    private func choose() {
        focus = index
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = node.bool("allowMultipleSelection") ?? true
        panel.canChooseDirectories = node.bool("canChooseDirectories") ?? false
        panel.canChooseFiles = node.bool("canChooseFiles") ?? true
        // An accessory app's panel opens behind the frontmost app without this.
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK else { return }
        onChange(node, panel.urls.map(\.path))
    }
}
