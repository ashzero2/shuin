import ShuinCore
import SwiftUI

/// Shown once per Mac: what Shuin is, a theme, and either sync or a library of welcome notes.
struct WelcomeSheet: View {
    @Environment(\.shuinColors) private var palette
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 0) {
            ShuinMark().frame(width: 58, height: 58)
            Text("Welcome to Shuin")
                .font(.system(size: 24, weight: .bold))
                .padding(.top, Space.l)
            Text("Tag-first notes, kept as plain markdown.")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .padding(.top, Space.xs)
            if model.cameFromSeal {
                Text("Seal is now Shuin. Your notes, settings and sync came across with it.")
                    .font(.callout)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Space.m)
                    .padding(.vertical, Space.s)
                    .frame(maxWidth: .infinity)
                    .background(Color.fieldFill, in: RoundedRectangle(cornerRadius: Radius.card))
                    .padding(.top, Space.l)
            }

            VStack(alignment: .leading, spacing: Space.l) {
                point("number", "Tags, not folders", "Type #anything in a note and it shows up in the sidebar.")
                point("doc.plaintext", "Plain markdown", "Notes stay readable text that you can export at any time.")
                point(
                    "arrow.triangle.2.circlepath", "Sync you own",
                    "Keep notes on this Mac, or sync them with a server you run.")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, Space.xl)

            VStack(alignment: .leading, spacing: Space.s) {
                Text("Theme").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                SettingsThemeGrid(selection: Binding(get: { model.themeID }, set: { model.themeID = $0 }))
            }

            HStack {
                Button("Set Up Sync…") { model.finishWelcome(settingUpSync: true) }
                Spacer()
                Button("Start Writing") { model.finishWelcome(settingUpSync: false) }
                    .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            .padding(.top, Space.l)
        }
        .padding(.horizontal, Space.xl + Space.s)
        .padding(.top, Space.xl + Space.s)
        .padding(.bottom, Space.xl)
        .frame(width: 500)
        .background(palette.editor)
    }

    private func point(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.m) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 14, weight: .semibold))
                Text(detail).font(.system(size: 13)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The app icon's mark (ADR-006): a shuin-red disc with a ring pressed into it. Brand, not theme, colours.
struct ShuinMark: View {
    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                Circle().fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0xB4 / 255, green: 0x41 / 255, blue: 0x2C / 255),
                            Color(red: 0x8E / 255, green: 0x30 / 255, blue: 0x1F / 255),
                        ],
                        startPoint: .top, endPoint: .bottom))
                Circle()
                    .strokeBorder(Color(red: 0xFA / 255, green: 0xF8 / 255, blue: 0xF4 / 255), lineWidth: side * 0.07)
                    .frame(width: side * 0.59, height: side * 0.59)
            }
            .frame(width: side, height: side)
        }
        .accessibilityHidden(true)
    }
}
