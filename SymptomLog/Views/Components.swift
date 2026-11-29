import SwiftUI

private struct ChipLabel: View {
    let text: String
    let on: Bool

    var body: some View {
        Text(text)
            .font(.subheadline.weight(on ? .semibold : .regular))
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.85)
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, 6)
            .background(on ? Color.accentColor : Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
            .foregroundStyle(on ? Color.white : Color.primary)
    }
}

/// Multiple choice.
struct ChipGrid<T: CaseIterable & Hashable & Labeled>: View where T.AllCases: RandomAccessCollection {
    @Binding var selection: Set<T>
    var minWidth: CGFloat = 104

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: minWidth), spacing: 8)], spacing: 8) {
            ForEach(Array(T.allCases), id: \.self) { item in
                let on = selection.contains(item)
                Button {
                    if on { selection.remove(item) } else { selection.insert(item) }
                } label: { ChipLabel(text: item.label, on: on) }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }
}

/// Single choice.
struct SingleChoiceChips<T: CaseIterable & Hashable & Labeled>: View where T.AllCases: RandomAccessCollection {
    @Binding var selection: T
    var minWidth: CGFloat = 90

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: minWidth), spacing: 8)], spacing: 8) {
            ForEach(Array(T.allCases), id: \.self) { item in
                let on = selection == item
                Button { selection = item } label: { ChipLabel(text: item.label, on: on) }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }
}

/// A number row. A tap anywhere on the row puts the cursor in the field.
struct NumberField<F: Hashable>: View {
    let title: String
    @Binding var text: String
    var unit: String = ""
    let field: F
    var focus: FocusState<F?>.Binding

    var body: some View {
        HStack {
            Text(title).fixedSize()
            TextField("--", text: $text)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .font(.title3.monospacedDigit())
                .focused(focus, equals: field)
                .frame(maxWidth: .infinity)
            if !unit.isEmpty {
                Text(unit).foregroundStyle(.secondary).frame(width: 52, alignment: .leading)
            }
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .onTapGesture { focus.wrappedValue = field }
    }
}

struct ActionButton: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: systemImage)
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(tint.gradient, in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(.primary)
                    Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(tint)
            }
            .contentShape(Rectangle())
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }
}

extension Flow {
    var color: Color {
        switch self {
        case .noFlow: .clear
        case .spotting: .pink.opacity(0.35)
        case .light: .red.opacity(0.45)
        case .medium: .red.opacity(0.65)
        case .heavy: .red.opacity(0.85)
        case .veryHeavy: Color(red: 0.55, green: 0.0, blue: 0.08)
        }
    }
}

extension String {
    var intValue: Int? { Int(trimmingCharacters(in: .whitespaces)) }
}

extension Calendar {
    func startOfMonth(for date: Date) -> Date {
        self.date(from: dateComponents([.year, .month], from: date))!
    }
}
