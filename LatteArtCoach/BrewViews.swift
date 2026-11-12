import LatteCore
import PhotosUI
import SwiftData
import SwiftUI

/// "Log this drink" on a result: brew and taste in a few lines, tap to edit.
struct DrinkLogCard: View {
  @Bindable var pour: Pour
  @State private var editing = false

  var body: some View {
    Button { editing = true } label: {
      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Text("Your drink").font(.display(.title3))
          Spacer()
          Text(lines.isEmpty ? "Log it" : "Edit").font(.ui(.subheadline, .semibold)).foregroundStyle(Color.crema)
        }
        if lines.isEmpty {
          Text("Log the beans, shot and how it tasted. It turns into grinder advice and shows what you like.")
            .font(.ui(.subheadline))
            .foregroundStyle(Color.pewter)
        } else {
          ForEach(lines, id: \.self) { line in
            Text(line).font(.ui(.subheadline)).foregroundStyle(Color.espresso)
          }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(.rect)
    }
    .buttonStyle(.pressCard)
    .accessibilityIdentifier("drink-card")
    .sheet(isPresented: $editing) { DrinkLogEditor(pour: pour) }
  }

  private var lines: [String] {
    let brew = pour.brew
    var lines: [String] = []
    if let name = brew.beanName {
      var beans = name
      if let roaster = brew.roaster { beans += " · \(roaster)" }
      if let days = brew.daysOffRoast(on: pour.date) { beans += " · \(days) day\(days == 1 ? "" : "s") off roast" }
      lines.append(beans)
    }
    if let shot = brew.shotSummary { lines.append(shot) }
    if let milk = brew.milk { lines.append("\(milk.displayName) milk") }
    let taste = pour.taste
    let tasteParts = [taste.balance?.displayName, taste.rating.map { String(repeating: "★", count: $0) },
                      taste.notes.isEmpty ? nil : taste.notes.joined(separator: ", ")].compactMap { $0 }
    if !tasteParts.isEmpty { lines.append("Tasted: " + tasteParts.joined(separator: " · ")) }
    return lines
  }
}

/// One sheet for the whole drink: how it tasted, the shot, beans and milk.
struct DrinkLogEditor: View {
  @Bindable var pour: Pour
  @Environment(\.dismiss) private var dismiss
  @Environment(\.modelContext) private var context
  @Query(sort: \Bean.addedAt, order: .reverse) private var beans: [Bean]
  @State private var addingBean = false

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 16) {
          VStack(alignment: .leading, spacing: 16) {
            Text("How it tasted").font(.display(.headline))
            TasteFields(pour: pour)
          }
          .card()

          VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
              Text("The shot").font(.display(.headline))
              Text(shotLine).font(.ui(.subheadline)).foregroundStyle(Color.pewter)
            }
            ShotFields(dose: $pour.doseGrams, yield: $pour.yieldGrams, seconds: $pour.shotSeconds)
            if let ratio {
              HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                  Text("Ratio").eyebrow()
                  Text("1 : \(ratio)").font(.readout(30)).contentTransition(.numericText())
                }
                Spacer()
                Text(targetLine).font(.ui(.footnote)).foregroundStyle(Color.pewter).multilineTextAlignment(.trailing)
              }
              .padding(16)
              .background(Color.well.opacity(0.7), in: .rect(cornerRadius: 18, style: .continuous))
            }
            HStack {
              Text("Grind setting").eyebrow()
              Spacer()
              TextField("e.g. 12", text: Binding(get: { pour.grindSetting ?? "" }, set: { pour.grindSetting = $0.isEmpty ? nil : $0 }))
                .font(.number(17))
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 140)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color.well.opacity(0.6), in: .capsule)
            Text("New pours start from your last pour's details, so you only change what changed.")
              .font(.ui(.footnote))
              .foregroundStyle(Color.pewter)
          }
          .card()

          VStack(alignment: .leading, spacing: 14) {
            Text("Beans").font(.display(.headline))
            Menu {
              Picker("Beans", selection: $pour.bean) {
                Text("None").tag(Bean?.none)
                ForEach(beans) { bean in
                  Text(bean.roaster.map { "\(bean.name) · \($0)" } ?? bean.name).tag(Bean?.some(bean))
                }
              }
            } label: {
              HStack(spacing: 12) {
                RoastBadge(level: pour.bean?.roastLevel)
                VStack(alignment: .leading, spacing: 2) {
                  Text(pour.bean?.name ?? "No beans logged").font(.ui(.body, .semibold)).foregroundStyle(Color.espresso)
                  if let roaster = pour.bean?.roaster { Text(roaster).font(.ui(.footnote)).foregroundStyle(Color.pewter) }
                }
                Spacer()
                Image(systemName: "chevron.up.chevron.down").font(.ui(.footnote, .semibold)).foregroundStyle(Color.pewter)
              }
              .contentShape(.rect)
            }
            .accessibilityLabel("Beans")
            Button { addingBean = true } label: {
              Label("Add new beans…", systemImage: "plus")
                .font(.ui(.subheadline, .semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Color.well.opacity(0.6), in: .capsule)
            }
            .buttonStyle(.press)
            .foregroundStyle(Color.crema)
            .accessibilityLabel("Add new beans…")
          }
          .card()

          VStack(alignment: .leading, spacing: 14) {
            Text("Milk").font(.display(.headline))
            FlowLayout {
              ForEach(BrewDetails.Milk.allCases) { milk in
                Chip(text: milk.displayName, selected: pour.milk == milk) {
                  withAnimation(.settle) { pour.milk = pour.milk == milk ? nil : milk }
                }
              }
            }
            .sensoryFeedback(.selection, trigger: pour.milk)
          }
          .card()
        }
        .padding(16)
      }
      .scrollDismissesKeyboard(.interactively)
      .background(Color.milk)
      .navigationTitle("Your drink")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done") {
            try? context.save()
            dismiss()
          }
        }
        // The number pad has no return key.
        ToolbarItemGroup(placement: .keyboard) {
          Spacer()
          Button("Done") {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
          }
        }
      }
      .sheet(isPresented: $addingBean) {
        NewBeanForm { bean in
          context.insert(bean)
          pour.bean = bean
          try? context.save()
        }
      }
    }
    .tint(.crema)
  }

  /// "18.5 g in · 37 g out · 28 s"
  private var shotLine: String {
    func f(_ v: Double?, _ unit: String, _ word: String) -> String? {
      v.map { "\($0.formatted(.number.precision(.fractionLength(0...1)))) \(unit)\(word)" }
    }
    let parts = [f(pour.doseGrams, "g", " in"), f(pour.yieldGrams, "g", " out"), f(pour.shotSeconds, "s", "")].compactMap { $0 }
    return parts.isEmpty ? "Pick one, then spin the wheel, or tap the keyboard to type." : parts.joined(separator: " · ")
  }

  /// The usual target for this roast.
  private var targetLine: String {
    let t = DialIn.target(for: pour.bean?.roastLevel)
    let roast = pour.bean?.roastLevel.map { "\($0.displayName) roast" } ?? "Espresso"
    return "\(roast)\n1:\(String(format: "%.1f", t.ratio.lowerBound))–\(String(format: "%.1f", t.ratio.upperBound)) in \(Int(t.seconds.lowerBound))–\(Int(t.seconds.upperBound)) s"
  }

  /// Yield over dose, as baristas say it: "1:2.0".
  private var ratio: String? {
    guard let dose = pour.doseGrams, let yield = pour.yieldGrams, dose > 0 else { return nil }
    return (yield / dose).formatted(.number.precision(.fractionLength(1)))
  }
}

/// A bag of beans: scan the label to fill it in, then check and fix. Also
/// edits a saved bag.
struct NewBeanForm: View {
  /// The saved bag being edited; nil for a new one.
  var editing: Bean?
  let onSave: (Bean) -> Void

  init(editing: Bean? = nil, onSave: @escaping (Bean) -> Void) {
    self.editing = editing
    self.onSave = onSave
  }
  @Environment(\.dismiss) private var dismiss
  @Query private var savedBeans: [Bean]
  @State private var name = ""
  @State private var roaster = ""
  @State private var knowsRoastDate = false
  @State private var roastDate = Date.now
  @State private var origin = ""
  @State private var process = ""
  @State private var variety = ""
  @State private var altitude = ""
  @State private var roastLevel: BeanLabel.RoastLevel?
  @State private var roastLevelIsGuess = false
  @State private var notes = ""
  @State private var labelText: String?
  @State private var myNotes = ""
  @State private var loaded = false
  // Scanning
  @State private var pickerItem: PhotosPickerItem?
  @State private var showingCamera = false
  @State private var scanning = false
  @State private var scanNote: String?

  var body: some View {
    NavigationStack {
      Form {
        Section {
          if scanning {
            HStack(spacing: 10) {
              ProgressView()
              Text("Reading the bag…").foregroundStyle(Color.pewter)
            }
            .frame(maxWidth: .infinity, minHeight: 96)
            .background(Color.card, in: .rect(cornerRadius: 20, style: .continuous))
          } else {
            HStack(spacing: 12) {
              if CameraPicker.isAvailable {
                Button { showingCamera = true } label: { ScanTile(title: "Scan the bag", symbol: "camera.viewfinder", prominent: true) }
                  .buttonStyle(.press)
                  .accessibilityIdentifier("scan-bag")
              }
              PhotosPicker(selection: $pickerItem, matching: .images) {
                ScanTile(title: CameraPicker.isAvailable ? "From photos" : "Choose a photo of the bag",
                         symbol: "photo.on.rectangle", prominent: !CameraPicker.isAvailable)
              }
              .buttonStyle(.press)
            }
            .padding(.bottom, 8)
          }
        } footer: {
          Text(scanNote ?? "Photograph the label and the details fill in. Read on this iPhone; nothing is uploaded.")
        }
        // The tiles are the surface; no row behind them.
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
        Section("Coffee") {
          TextField("Name, e.g. Guji Hambela", text: $name)
          TextField("Roaster", text: $roaster)
        }
        .listRowBackground(Color.card)
        Section {
          Toggle("Roast date on the bag", isOn: $knowsRoastDate)
          if knowsRoastDate {
            DatePicker("Roasted", selection: $roastDate, in: ...Date.now, displayedComponents: .date)
          }
          VStack(alignment: .leading, spacing: 10) {
            Text("Roast level").eyebrow()
            SlidingPicker(options: BeanLabel.RoastLevel.allCases,
                          selection: Binding(get: { roastLevel }, set: { roastLevel = $0; roastLevelIsGuess = false }),
                          allowsNone: true) { level, _ in
              Text(level == .mediumDark ? "Med-dark" : level.displayName).font(.ui(.footnote, .semibold))
            }
          }
          .padding(.vertical, 4)
        } header: {
          Text("Roast")
        } footer: {
          Text(roastLevelIsGuess
            ? "Roast level guessed from the bag; change it if you know otherwise."
            : "Freshness changes the crema, and the crema changes how your art turns out.")
        }
        .listRowBackground(Color.card)
        Section("From the bag") {
          TextField("Origin", text: $origin)
          TextField("Process, e.g. washed", text: $process)
          TextField("Variety", text: $variety)
          TextField("Altitude", text: $altitude)
          TextField("Tasting notes, comma separated", text: $notes, axis: .vertical)
        }
        .listRowBackground(Color.card)
        Section("Your notes") {
          TextField("Anything to remember about this bag", text: $myNotes, axis: .vertical)
        }
        .listRowBackground(Color.card)
        if let labelText, !labelText.isEmpty {
          Section {
            DisclosureGroup("Text read from the bag") {
              Text(labelText).font(.footnote.monospaced()).textSelection(.enabled)
              Button { UIPasteboard.general.string = labelText } label: { Label("Copy", systemImage: "doc.on.doc") }
            }
          }
          .listRowBackground(Color.card)
        }
      }
      .scrollContentBackground(.hidden)
      .background(Color.milk)
      .navigationTitle(editing == nil ? "New beans" : "Edit beans")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save") { save() }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
        }
      }
      .onChange(of: pickerItem) { _, item in
        guard let item else { return }
        pickerItem = nil
        Task { if let data = try? await item.loadTransferable(type: Data.self) { await scan(data) } }
      }
      .fullScreenCover(isPresented: $showingCamera) {
        CameraPicker { data in
          showingCamera = false
          if let data { Task { await scan(data) } }
        }
        .ignoresSafeArea()
      }
      .onAppear(perform: load)
    }
    .tint(.crema)
  }

  private func load() {
    guard !loaded, let bean = editing else { return }
    loaded = true
    name = bean.name
    roaster = bean.roaster ?? ""
    knowsRoastDate = bean.roastDate != nil
    roastDate = bean.roastDate ?? .now
    origin = bean.origin ?? ""
    process = bean.process ?? ""
    variety = bean.variety ?? ""
    altitude = bean.altitude ?? ""
    roastLevel = bean.roastLevel
    roastLevelIsGuess = bean.roastLevelIsGuess
    notes = bean.tastingNotes.joined(separator: ", ")
    labelText = bean.labelText
    myNotes = bean.notes ?? ""
  }

  private func scan(_ data: Data) async {
    scanning = true
    defer { scanning = false }
    guard let result = try? await BagScanner.scan(data), !result.text.isEmpty else {
      scanNote = "Couldn't read any text. Try a closer, sharper photo of the label."
      return
    }
    let label = result.label
    // Only fill what was found; keep anything already typed.
    func fill(_ field: inout String, _ value: String?) { if field.isEmpty, let value { field = value } }
    fill(&name, result.name)
    // A roaster already saved under a near spelling ("Viotoring Coffee" for
    // "Motoring Coffee", whose stylized M reads as "VI") is that roaster.
    fill(&roaster, result.roaster.map { BeanLabelParser.closest($0, among: savedBeans.compactMap(\.roaster)) ?? $0 })
    fill(&origin, label.origin)
    fill(&process, label.process)
    fill(&variety, label.variety)
    fill(&altitude, label.altitude)
    if notes.isEmpty, !label.tastingNotes.isEmpty { notes = label.tastingNotes.joined(separator: ", ") }
    if let date = label.roastDate { roastDate = date; knowsRoastDate = true }
    if roastLevel == nil, let level = label.roastLevel { roastLevel = level; roastLevelIsGuess = label.roastLevelIsGuess }
    labelText = result.text
    let found = [label.roastDate == nil ? nil : "roast date", label.origin, label.process, label.tastingNotes.isEmpty ? nil : "tasting notes"]
      .compactMap { $0 }
    scanNote = found.isEmpty
      ? "Read the bag but found few details. Check and fill in the rest."
      : "Filled in from the bag. Check everything before saving."
  }

  private func save() {
    func clean(_ s: String) -> String? {
      let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
      return t.isEmpty ? nil : t
    }
    let bean = editing ?? Bean(name: "Beans")
    bean.name = clean(name) ?? "Beans"
    bean.roaster = clean(roaster)
    bean.roastDate = knowsRoastDate ? roastDate : nil
    bean.notes = clean(myNotes)
    bean.origin = clean(origin)
    bean.process = clean(process)
    bean.variety = clean(variety)
    bean.altitude = clean(altitude)
    bean.roastLevel = roastLevel
    bean.roastLevelIsGuess = roastLevelIsGuess
    bean.tastingNotes = notes.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    bean.labelText = labelText
    onSave(bean)
    dismiss()
  }
}

/// A large tile to start a bag scan: the camera in crema, the library plain.
private struct ScanTile: View {
  let title: String
  let symbol: String
  let prominent: Bool

  var body: some View {
    VStack(spacing: 8) {
      Image(systemName: symbol).font(.ui(.title2, .medium))
      Text(title).font(.ui(.subheadline, .semibold)).multilineTextAlignment(.center)
    }
    .foregroundStyle(prominent ? Color.white : Color.crema)
    .frame(maxWidth: .infinity, minHeight: 96)
    .background(prominent ? Color.crema : Color.well.opacity(0.6), in: .rect(cornerRadius: 20, style: .continuous))
    .contentShape(.rect)
  }
}
