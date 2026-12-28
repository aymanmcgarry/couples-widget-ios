import SwiftUI

/// The days together, between the two clocks. Not there until one of them sets a date.
struct DaysTogether: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        TimelineView(.everyMinute) { moment in
            if let count = model.state.couple?.since.flatMap({ Together.days(since: $0, now: AppClock.at(moment.date), in: .current) }) {
                Button { model.sheet = .together } label: {
                    Text(count == 0 ? "Since today" : count == 1 ? "1 day" : "\(count) days")
                        .font(.sans(17, .body))
                        .readsNormally()
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 34)
                        .background(Color.ink.opacity(0.42), in: Capsule())
                        .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel(Text(daysWords(count)))
            }
        }
        .fixedSize()
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

private func daysWords(_ count: Int) -> LocalizedStringResource {
    switch count {
    case 0: "Since today"
    case 1: "1 day together"
    default: "\(count) days together"
    }
}

/// Sets, changes or removes the date. It is the same for both people.
struct TogetherView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var day = AppClock.now

    var body: some View {
        let state = model.state
        let since = state.couple?.since
        let count = Together.days(since: Together.text(day, in: .current), now: AppClock.now, in: .current) ?? 0
        VStack(spacing: 0) {
            PageTop("Together since") { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Title(daysWords(count), size: 26)
                    DatePicker("Together since", selection: $day, in: ...AppClock.now, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .labelsHidden()
                        .tint(.sky)
                        .environment(\.colorScheme, .light)
                        .padding(8)
                        .background(Color.mist, in: RoundedRectangle(cornerRadius: 26))
                    Say("\(state.partnerName) gets the same date. Either of you can change it or remove it.")
                    Button("Save") {
                        model.setSince(Together.text(day, in: .current))
                        dismiss()
                    }
                    .buttonStyle(BigButton())
                    if since != nil {
                        Button("Remove the date", role: .destructive) {
                            model.setSince(nil)
                            dismiss()
                        }
                        .buttonStyle(BigButton(fill: .mist, text: .stop))
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity)
            }
        }
        .background(.white)
        // Tall enough on iPad for the calendar and both buttons.
        .presentationSizing(.page)
        .preferredColorScheme(.light)
        .onAppear { if let date = since.flatMap({ Together.date($0, in: .current) }) { day = min(date, AppClock.now) } }
    }
}
