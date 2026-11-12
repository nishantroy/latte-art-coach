import Charts
import LatteCore
import SwiftData
import SwiftUI

/// Every bag of beans, with what the user's ratings say they like.
struct BeansView: View {
  @Environment(\.modelContext) private var context
  @Query(sort: \Bean.addedAt, order: .reverse) private var beans: [Bean]
  @Query private var pours: [Pour]
  @State private var adding = false

  var body: some View {
    List {
      Section {
        let preferences = TastePreferences(records: pours.map(\.record))
        if preferences.findings.isEmpty {
          Text(preferences.ratedDrinks == 0
            ? "Rate how your drinks taste (tap “Your drink” on a result) and this fills in with what you like."
            : "\(preferences.ratedDrinks) rated drink\(preferences.ratedDrinks == 1 ? "" : "s") so far. Comparisons show up once there are \(TastePreferences.minimumDrinks)+ drinks of each kind.")
            .font(.ui(.subheadline))
            .foregroundStyle(Color.pewter)
        }
        ForEach(preferences.findings) { finding in
          Label(finding.text, systemImage: icon(finding.kind)).font(.ui(.subheadline))
        }
      } header: {
        Text("What you like")
      }
      .listRowBackground(Color.card)
      .accessibilityIdentifier("preferences")

      if beans.isEmpty {
        ContentUnavailableView {
          Label("No beans yet", systemImage: "bag")
        } description: {
          Text("Add a bag, or scan its label, and log it on your pours.")
        } actions: {
          Button("Add beans") { adding = true }.buttonStyle(.borderedProminent)
        }
      } else {
        Section("Bags") {
          ForEach(beans) { bean in
            NavigationLink(value: Route.bean(bean)) { BeanRow(bean: bean).zoomSource(bean.persistentModelID) }
          }
          .onDelete { offsets in
            for index in offsets { context.delete(beans[index]) }
            try? context.save()
          }
        }
        .listRowBackground(Color.card)
      }
    }
    .scrollContentBackground(.hidden)
    .background(Color.milk)
    .navigationTitle("Beans")
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        Button { adding = true } label: { Label("Add beans", systemImage: "plus") }
          .accessibilityIdentifier("add-beans")
      }
    }
    .sheet(isPresented: $adding) {
      NewBeanForm { bean in
        context.insert(bean)
        try? context.save()
      }
    }
  }

  private func icon(_ kind: TastePreferences.Finding.Kind) -> String {
    switch kind {
    case .roast: "flame"
    case .origin: "globe.americas"
    case .process: "drop"
    case .flavor: "leaf"
    case .notes: "text.bubble"
    case .milk: "cup.and.saucer"
    }
  }
}

private struct BeanRow: View {
  let bean: Bean

  var body: some View {
    let summary = bean.summary
    HStack(spacing: 12) {
      RoastBadge(level: bean.roastLevel)
      VStack(alignment: .leading, spacing: 3) {
        HStack {
          Text(bean.name).font(.ui(.body, .semibold))
          Spacer()
          if let rating = summary.averageRating {
            Text(String(format: "%.1f★", rating)).font(.ui(.subheadline, tabular: true)).foregroundStyle(Color.measure)
          }
        }
        Text(BeanFacts.line(bean)).font(.ui(.footnote)).foregroundStyle(Color.pewter)
        Text(summary.pourCount == 0 ? "No pours yet"
          : "\(summary.pourCount) pour\(summary.pourCount == 1 ? "" : "s") · art avg \(Int((summary.averageScore ?? 0).rounded()))")
          .font(.ui(.footnote))
          .foregroundStyle(Color.pewter)
      }
    }
    .padding(.vertical, 2)
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("bean-row")
  }
}

/// A bag glyph in the roast's color: pale for light, near black for dark.
struct RoastBadge: View {
  let level: BeanLabel.RoastLevel?

  var body: some View {
    Image(systemName: "bag.fill")
      .font(.system(size: 17, weight: .semibold))
      .foregroundStyle(level == nil ? Color.crema : .white)
      .frame(width: 40, height: 40)
      .background(fill, in: .rect(cornerRadius: 12))
      .accessibilityHidden(true)
  }

  private var fill: Color {
    switch level {
    case .light: Color(light: 0xC9925A, dark: 0xC9925A)
    case .medium: Color(light: 0xA0642F, dark: 0xB27440)
    case .mediumDark: Color(light: 0x6E4122, dark: 0x8A5532)
    case .dark: Color(light: 0x3B2416, dark: 0x5A3826)
    case nil: Color.crema.opacity(0.14)
    }
  }
}

enum BeanFacts {
  /// "Onyx · Ethiopia · washed · light · 12 days off roast"
  static func line(_ bean: Bean, on date: Date = .now) -> String {
    var parts = [bean.roaster, bean.origin, bean.process?.lowercased(), bean.roastLevel?.displayName.lowercased()].compactMap { $0 }
    if let roast = bean.roastDate,
       let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: roast), to: Calendar.current.startOfDay(for: date)).day {
      parts.append("\(days) day\(days == 1 ? "" : "s") off roast")
    }
    return parts.isEmpty ? "No details yet" : parts.joined(separator: " · ")
  }
}

/// One bag over time: how its drinks tasted, how the art went, and the grind
/// that worked.
struct BeanDetailView: View {
  @Bindable var bean: Bean
  @Environment(\.modelContext) private var context
  @Query private var allPours: [Pour]
  @State private var editing = false

  private var pours: [Pour] { bean.pours.sorted { $0.date < $1.date } }

  var body: some View {
    let summary = bean.summary
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        VStack(alignment: .leading, spacing: 6) {
          Text(BeanFacts.line(bean)).font(.ui(.subheadline)).foregroundStyle(Color.pewter)
          if !bean.tastingNotes.isEmpty {
            Text("On the bag: " + bean.tastingNotes.joined(separator: ", ")).font(.ui(.subheadline))
          }
          if bean.roastLevelIsGuess, bean.roastLevel != nil {
            Text("Roast level guessed from the bag.").font(.ui(.caption)).foregroundStyle(Color.pewter)
          }
        }

        HStack(spacing: 0) {
          stat("\(summary.pourCount)", "Pours")
          Divider().frame(height: 36)
          stat(summary.averageScore.map { "\(Int($0.rounded()))" } ?? "–", "Art")
          Divider().frame(height: 36)
          stat(summary.averageRating.map { String(format: "%.1f", $0) } ?? "–", "Taste ★")
          Divider().frame(height: 36)
          stat(summary.usualBalance?.displayName ?? "–", "Usually")
        }
        .card()

        if pours.count >= 2 { chart.card() }

        if let best = DialIn.bestSettings(for: BrewDetails(beanName: bean.name, roaster: bean.roaster),
                                          in: allPours.map(\.record)) {
          VStack(alignment: .leading, spacing: 4) {
            Label(best.title, systemImage: "dial.medium").font(.ui(.subheadline, .bold))
            Text(best.detail).font(.ui(.subheadline)).foregroundStyle(Color.pewter)
          }
          .card()
        }

        if !noticed.isEmpty {
          VStack(alignment: .leading, spacing: 6) {
            Text("Flavors you noticed").font(.display(.title3))
            Text(noticed.map { "\($0.note) (\($0.count)×)" }.joined(separator: ", ")).font(.ui(.subheadline))
          }
          .card()
        }

        if let notes = bean.notes {
          VStack(alignment: .leading, spacing: 6) {
            Text("Your notes").font(.display(.title3))
            Text(notes).font(.ui(.subheadline))
          }
          .card()
        }

        if !pours.isEmpty {
          VStack(alignment: .leading, spacing: 8) {
            Text("Pours").font(.display(.title3))
            ForEach(pours.reversed()) { pour in
              NavigationLink(value: Route.pour(pour)) {
                HStack {
                  Text(pour.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute()))
                    .font(.ui(.subheadline))
                  Spacer()
                  if let stars = pour.drinkRating { Text("\(stars)★").font(.ui(.subheadline)).foregroundStyle(Color.measure) }
                  Text("\(pour.score)").font(.number(17)).foregroundStyle(pour.score >= 65 ? Color.espresso : Color.weak)
                  Image(systemName: "chevron.right").font(.ui(.caption)).foregroundStyle(Color.faint)
                }
                .padding(.vertical, 4)
                .contentShape(.rect)
                .zoomSource(pour.persistentModelID)
              }
              .buttonStyle(.pressCard)
            }
          }
          .card()
        }
      }
      .padding()
    }
    .background(Color.milk)
    .navigationTitle(bean.name)
    .navigationBarTitleDisplayMode(.large)
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        Button("Edit") { editing = true }.accessibilityIdentifier("edit-beans")
      }
    }
    .sheet(isPresented: $editing) {
      NewBeanForm(editing: bean) { _ in try? context.save() }
    }
  }

  private var noticed: [(note: String, count: Int)] {
    Dictionary(grouping: pours.flatMap(\.tastedNotes)) { $0 }.map { ($0.key, $0.value.count) }
      .sorted { ($0.count, $1.note) > ($1.count, $0.note) }
  }

  private var chart: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("Over time").font(.display(.title3))
      Chart {
        ForEach(pours) { pour in
          AreaMark(x: .value("Date", pour.date), y: .value("Score", pour.score))
            .interpolationMethod(.monotone)
            .foregroundStyle(LinearGradient(colors: [Color.measure.opacity(0.25), Color.measure.opacity(0)], startPoint: .top, endPoint: .bottom))
          LineMark(x: .value("Date", pour.date), y: .value("Score", pour.score))
            .interpolationMethod(.monotone)
            .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
            .foregroundStyle(by: .value("Series", "Art score"))
          PointMark(x: .value("Date", pour.date), y: .value("Score", pour.score))
            .symbolSize(30)
            .foregroundStyle(by: .value("Series", "Art score"))
          if let stars = pour.drinkRating {
            PointMark(x: .value("Date", pour.date), y: .value("Score", stars * 20))
              .foregroundStyle(by: .value("Series", "Taste ★×20"))
              .symbol(.diamond)
              .symbolSize(70)
          }
        }
      }
      .chartForegroundStyleScale(["Art score": Color.measure, "Taste ★×20": Color.espresso])
      .chartYScale(domain: 0...100)
      .chartYAxis { AxisMarks(values: [0, 50, 100]) { AxisGridLine(); AxisValueLabel() } }
      .chartLegend(position: .top, alignment: .leading)
      .chartXScale(range: .plotDimension(padding: 10))
      .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel(format: .dateTime.month(.abbreviated).day()) } }
      .frame(height: 160)
    }
  }

  private func stat(_ value: String, _ label: String) -> some View {
    VStack(spacing: 4) {
      Text(value).font(.readout(26)).minimumScaleFactor(0.5).lineLimit(1)
      Text(label).eyebrow()
    }
    .frame(maxWidth: .infinity)
  }
}
