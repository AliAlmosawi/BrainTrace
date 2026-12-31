//
//  AvatarPickerView.swift
//  BrainTrace
//
//  Feature 1 · "Choose an avatar" (Sayed Ali).
//  Pick a ready-made character, then fine-tune the shape, colours, eyes and extra.
//  Opened from profile setup (Edit avatar) and from Edit profile.
//

import SwiftUI

struct AvatarPickerView: View {
    /// The avatar being edited. Only changed when the player taps Save.
    @Binding var avatar: AvatarStyle?

    @Environment(\.dismiss) private var dismiss
    @State private var draft: AvatarStyle

    init(avatar: Binding<AvatarStyle?>) {
        _avatar = avatar
        _draft = State(initialValue: avatar.wrappedValue ?? AvatarStyle.presets[0])
    }

    private let grid = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    AvatarView(style: draft, size: 132)
                        .overlay(Circle().stroke(Color.btPrimary.opacity(0.15), lineWidth: 1))
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)
                        .animation(.snappy, value: draft)

                    section("CHARACTERS") {
                        LazyVGrid(columns: grid, spacing: 12) {
                            ForEach(AvatarStyle.presets, id: \.self) { preset in
                                Button { draft = preset } label: {
                                    AvatarView(style: preset, size: 64)
                                        .overlay(Circle().stroke(Color.btPrimary,
                                                                 lineWidth: draft == preset ? 3 : 0))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    section("SHAPE") {
                        chips(AvatarStyle.Head.allCases, selected: draft.head, title: \.title) { draft.head = $0 }
                    }

                    section("COLOUR") {
                        swatches(AvatarPalette.bodies, selected: draft.color) { draft.color = $0 }
                    }

                    section("BACKGROUND") {
                        swatches(AvatarPalette.backgrounds, selected: draft.background) { draft.background = $0 }
                    }

                    section("EYES") {
                        chips(AvatarStyle.Eyes.allCases, selected: draft.eyes, title: \.title) { draft.eyes = $0 }
                    }

                    section("EXTRA") {
                        chips(AvatarStyle.Extra.allCases, selected: draft.extra, title: \.title) { draft.extra = $0 }
                    }
                }
                .btReadableWidth()
                .padding()
            }
            .background(BrainTraceBackground())
            .navigationTitle("Choose an avatar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        avatar = draft
                        dismiss()
                    }
                    .bold()
                }
            }
        }
    }

    // MARK: Pieces

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            BTSectionTitle(text: title)
            content()
        }
    }

    private func swatches(_ colors: [AvatarPalette.RGB], selected: Int,
                          pick: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 6) {
            ForEach(colors.indices, id: \.self) { index in
                Button { pick(index) } label: {
                    Circle()
                        .fill(colors[index].color)
                        .frame(width: 30, height: 30)
                        .overlay(Circle().stroke(Color.btInk.opacity(0.12), lineWidth: 1))
                        .padding(3)
                        .overlay(Circle().stroke(Color.btPrimary, lineWidth: selected == index ? 2.5 : 0))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Colour \(index + 1)")
                .accessibilityAddTraits(selected == index ? .isSelected : [])
            }
        }
    }

    private func chips<Option: Hashable & Identifiable>(_ options: [Option], selected: Option,
                                                         title: KeyPath<Option, String>,
                                                         pick: @escaping (Option) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(options) { option in
                    let isOn = option == selected
                    Button { pick(option) } label: {
                        Text(option[keyPath: title])
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(isOn ? Color.btOnPrimary : Color.btPrimary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(isOn ? Color.btPrimary : Color.btSurface, in: Capsule())
                            .overlay(Capsule().stroke(Color.btPrimary.opacity(isOn ? 0 : 0.2)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

#Preview {
    @Previewable @State var avatar: AvatarStyle? = nil
    AvatarPickerView(avatar: $avatar)
}
