import ShuinCore
import ShuinEditor
import SwiftUI

struct QuickCaptureView: View {
    @Environment(\.shuinColors) private var palette
    @Environment(QuickCapture.self) private var capture

    var body: some View {
        @Bindable var capture = capture
        VStack(spacing: 0) {
            CaptureEditor(controller: capture.editor)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Rectangle().fill(Color.hairline).frame(height: 1)
            HStack(spacing: Space.s) {
                Picker("Save to", selection: $capture.destination) {
                    ForEach(CaptureSettings.Destination.allCases) { Text($0.label).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
                if capture.destination == .note {
                    TextField("Tag (optional)", text: $capture.tag)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 150)
                        .foregroundStyle(tagIsValid ? Color.primary : Color.red)
                }
                Spacer()
                Text("⌘↩ to save · esc to close")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.tertiary)
                Button("Save") { capture.save() }
                    .disabled(Capture.cleaned(capture.draft) == nil)
            }
            .controlSize(.small)
            .padding(.horizontal, Space.l)
            .padding(.vertical, Space.m)
        }
        .frame(width: 560, height: 250)
        .background(palette.editor)
    }

    private var tagIsValid: Bool {
        capture.tag.isEmpty || TagEdit.normalizedName(capture.tag) != nil
    }
}

/// The editor you write notes in, so markdown and tags look the same as they will in the note.
private struct CaptureEditor: NSViewRepresentable {
    let controller: EditorController

    func makeNSView(context: Context) -> NSScrollView {
        controller.textView.placeholder = "Capture a thought. The first line becomes its title."
        controller.textView.textContainerInset = NSSize(width: 0, height: 26)
        controller.scrollView.automaticallyAdjustsContentInsets = false
        controller.textView.backgroundColor = .shuinEditor
        return controller.scrollView
    }

    func updateNSView(_ view: NSScrollView, context: Context) {}
}
