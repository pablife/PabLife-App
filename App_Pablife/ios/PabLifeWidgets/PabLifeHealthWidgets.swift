import SwiftUI
import UIKit
import WidgetKit

// Meu ciclo, Minha gestação e Minhas metas. As contas (dia do ciclo, semana)
// são feitas aqui, a partir da data gravada pelo app.

private let group = "group.com.pablife.pablifeapp"
private let roseBg = Color(red: 1, green: 228 / 255, blue: 242 / 255)
private let roseText = Color(red: 168 / 255, green: 51 / 255, blue: 111 / 255)
private let plum = Color(red: 58 / 255, green: 29 / 255, blue: 79 / 255)
private let plumSoft = Color(red: 94 / 255, green: 74 / 255, blue: 102 / 255)
private let pinkBar = Color(red: 1, green: 142 / 255, blue: 207 / 255)
private let lilacBg = Color(red: 238 / 255, green: 237 / 255, blue: 1)
private let lilacText = Color(red: 63 / 255, green: 58 / 255, blue: 140 / 255)
private let violet = Color(red: 141 / 255, green: 132 / 255, blue: 240 / 255)
private let ink = Color(red: 5 / 255, green: 47 / 255, blue: 51 / 255)
private let accent = Color(red: 19 / 255, green: 184 / 255, blue: 178 / 255)
private let onInk = Color(red: 251 / 255, green: 250 / 255, blue: 252 / 255)
private let onInkSoft = Color(red: 157 / 255, green: 227 / 255, blue: 224 / 255)

private func openURL(_ target: String) -> URL {
  URL(string: "pablife://widget?homeWidget&abrir=\(target)")!
}

extension View {
  @ViewBuilder
  func pabFill(_ color: Color) -> some View {
    if #available(iOS 17.0, *) {
      containerBackground(for: .widget) { color }
    } else {
      background(color)
    }
  }
}

struct HealthData {
  let logged: Bool
  let visible: Bool
  let discreet: Bool
  let trail: String?
  let lastPeriod: Date?
  let cycleLength: Int
  let goalTitle: String?
  let goalDone: Int?
  let goalTotal: Int?
  let goalsCount: Int
  let d: UserDefaults?

  static func read() -> HealthData {
    let d = UserDefaults(suiteName: group)
    var last: Date?
    if let raw = d?.string(forKey: "pab_last_period") {
      let p = raw.split(separator: "-").compactMap { Int($0) }
      if p.count == 3 {
        last = Calendar.current.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
      }
    }
    let len = Int(d?.string(forKey: "pab_cycle_len") ?? "") ?? 28
    return HealthData(
      logged: d?.string(forKey: "pab_logged") == "1",
      visible: d?.string(forKey: "pab_health_visible") == "1",
      discreet: d?.string(forKey: "pab_discreet") == "1",
      trail: d?.string(forKey: "pab_trail"),
      lastPeriod: last,
      cycleLength: (15...60).contains(len) ? len : 28,
      goalTitle: d?.string(forKey: "pab_goal_title"),
      goalDone: Int(d?.string(forKey: "pab_goal_done") ?? ""),
      goalTotal: Int(d?.string(forKey: "pab_goal_total") ?? ""),
      goalsCount: Int(d?.string(forKey: "pab_goals_count") ?? "") ?? 0,
      d: d
    )
  }

  func daysSincePeriod(_ now: Date) -> Int? {
    guard let last = lastPeriod else { return nil }
    let cal = Calendar.current
    let n = cal.dateComponents([.day], from: cal.startOfDay(for: last), to: cal.startOfDay(for: now)).day ?? -1
    return n < 0 ? nil : n
  }

  func babyImage(refWeek: Int) -> UIImage? {
    guard let path = d?.string(forKey: "pab_baby_\(refWeek)") else { return nil }
    return UIImage(contentsOfFile: path)
  }
}

struct HealthEntry: TimelineEntry {
  let date: Date
  let data: HealthData
}

/// Redesenha todo dia à meia-noite (dia do ciclo e semana mudam sozinhos).
struct HealthProvider: TimelineProvider {
  func placeholder(in context: Context) -> HealthEntry { HealthEntry(date: Date(), data: .read()) }
  func getSnapshot(in context: Context, completion: @escaping (HealthEntry) -> Void) {
    completion(HealthEntry(date: Date(), data: .read()))
  }
  func getTimeline(in context: Context, completion: @escaping (Timeline<HealthEntry>) -> Void) {
    let data = HealthData.read()
    let cal = Calendar.current
    let today = cal.startOfDay(for: Date())
    var entries = [HealthEntry(date: Date(), data: data)]
    for i in 1...7 {
      if let d = cal.date(byAdding: .day, value: i, to: today) {
        entries.append(HealthEntry(date: d, data: data))
      }
    }
    completion(Timeline(entries: entries, policy: .atEnd))
  }
}

struct LockedView: View {
  let label: String
  let color: Color
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(label).font(.caption.bold()).foregroundColor(color)
      Spacer(minLength: 0)
      Image(systemName: "lock").font(.system(size: 22, weight: .semibold)).foregroundColor(color)
      Text("Toque para ver no app").font(.caption.bold()).foregroundColor(color)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }
}

struct MessageView: View {
  let label: String
  let text: String
  let color: Color
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(label).font(.caption.bold()).foregroundColor(color)
      Spacer(minLength: 0)
      Text(text).font(.caption).foregroundColor(color)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }
}

struct Bar: View {
  let fraction: Double
  let fill: Color
  let track: Color
  var body: some View {
    GeometryReader { g in
      ZStack(alignment: .leading) {
        Capsule().fill(track)
        Capsule().fill(fill).frame(width: max(6, g.size.width * min(max(fraction, 0), 1)))
      }
    }
    .frame(height: 6)
  }
}

// MARK: - Meu ciclo

struct CycleView: View {
  let entry: HealthEntry
  var body: some View {
    let d = entry.data
    let isCycle = d.trail == "cycle" || d.trail == "conceive"
    let elapsed = d.daysSincePeriod(entry.date)
    return Group {
      if !d.logged {
        MessageView(label: "Meu ciclo", text: "Entre no PabLife", color: roseText)
      } else if !isCycle || elapsed == nil {
        MessageView(label: "Meu ciclo", text: "Acompanhe seu ciclo na Saúde da Mulher", color: roseText)
      } else if !d.visible {
        LockedView(label: "Saúde da Mulher", color: roseText)
      } else {
        let len = d.cycleLength
        let day = elapsed! % len + 1
        let next = len - elapsed! % len
        VStack(alignment: .leading, spacing: 4) {
          Text("Meu ciclo").font(.caption.bold()).foregroundColor(roseText)
          Spacer(minLength: 0)
          Text("Dia \(day)").font(.system(size: 32, weight: .bold)).foregroundColor(plum)
          Text(next == 1 ? "Próxima amanhã" : "Próxima em \(next) dias").font(.caption).foregroundColor(plumSoft)
          Bar(fraction: Double(day) / Double(len), fill: pinkBar, track: pinkBar.opacity(0.3)).padding(.top, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      }
    }
    .pabFill(roseBg)
    .widgetURL(openURL("ciclo"))
  }
}

struct CycleWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "PabLifeCiclo", provider: HealthProvider()) { CycleView(entry: $0) }
      .configurationDisplayName("Meu ciclo")
      .description("Dia do ciclo e próxima menstruação. Começa no modo discreto.")
      .supportedFamilies([.systemSmall])
  }
}

// MARK: - Minha gestação

struct PregnancyView: View {
  @Environment(\.widgetFamily) var family
  let entry: HealthEntry

  var body: some View {
    let d = entry.data
    let elapsed = d.daysSincePeriod(entry.date)
    return Group {
      if !d.logged {
        MessageView(label: "Minha gestação", text: "Entre no PabLife", color: lilacText)
      } else if d.trail != "pregnancy" || elapsed == nil {
        MessageView(label: "Minha gestação", text: "Registre sua gestação na Saúde da Mulher", color: lilacText)
      } else if !d.visible {
        LockedView(label: "Minha jornada", color: lilacText)
      } else {
        let week = elapsed! / 7
        let left = (280 - elapsed! + 6) / 7
        let ref = min(max(Int((Double(week) / 4).rounded()) * 4, 8), 40)
        let tri = week <= 13 ? "1º trimestre" : week <= 27 ? "2º trimestre" : "3º trimestre"
        VStack(alignment: .leading, spacing: 6) {
          Text("Minha gestação").font(.caption.bold()).foregroundColor(lilacText)
          Spacer(minLength: 0)
          HStack(spacing: 10) {
            if family != .systemSmall, let img = d.babyImage(refWeek: ref) {
              Image(uiImage: img).resizable().scaledToFill()
                .frame(width: 56, height: 56).clipShape(Circle())
            }
            VStack(alignment: .leading, spacing: 2) {
              Text("Semana \(week)").font(.system(size: 24, weight: .bold)).foregroundColor(plum)
              Text(tri).font(.caption).foregroundColor(lilacText)
            }
          }
          Bar(fraction: Double(week) / 40, fill: violet, track: violet.opacity(0.25))
          Text(left <= 0 ? "Data provável do parto chegou" : left == 1 ? "Falta 1 semana" : "Faltam \(left) semanas")
            .font(.caption2).foregroundColor(lilacText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      }
    }
    .pabFill(lilacBg)
    .widgetURL(openURL("gestacao"))
  }
}

struct PregnancyWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "PabLifeGestacao", provider: HealthProvider()) { PregnancyView(entry: $0) }
      .configurationDisplayName("Minha gestação")
      .description("Semana, trimestre e ilustração do bebê. Começa no modo discreto.")
      .supportedFamilies([.systemSmall, .systemMedium])
  }
}

// MARK: - Minhas metas

struct GoalsView: View {
  let entry: HealthEntry
  var body: some View {
    let d = entry.data
    return Group {
      if !d.logged {
        MessageView(label: "Minhas metas", text: "Entre no PabLife", color: onInkSoft)
      } else if d.goalTitle == nil {
        MessageView(label: "Minhas metas", text: "Nenhuma meta em andamento. Toque para criar.", color: onInkSoft)
      } else if d.discreet {
        VStack(alignment: .leading, spacing: 2) {
          Text("Minhas metas").font(.caption).foregroundColor(accent)
          Spacer(minLength: 0)
          Text("\(d.goalsCount)").font(.system(size: 34, weight: .bold)).foregroundColor(onInk)
          Text(d.goalsCount == 1 ? "meta em andamento" : "metas em andamento").font(.caption).foregroundColor(onInkSoft)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      } else {
        VStack(alignment: .leading, spacing: 6) {
          Text("Meta em andamento").font(.caption).foregroundColor(accent)
          Spacer(minLength: 0)
          Text(d.goalTitle ?? "").font(.system(size: 18, weight: .bold)).foregroundColor(onInk).lineLimit(2)
          if let done = d.goalDone, let total = d.goalTotal, total > 0 {
            Bar(fraction: Double(done) / Double(total), fill: accent, track: Color.white.opacity(0.12))
            Text("\(done) de \(total) dias cumpridos").font(.caption).foregroundColor(onInkSoft)
          } else {
            Text("Toque para ver no app").font(.caption).foregroundColor(onInkSoft)
          }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      }
    }
    .pabFill(ink)
    .widgetURL(openURL("metas"))
  }
}

struct GoalsWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "PabLifeMetas", provider: HealthProvider()) { GoalsView(entry: $0) }
      .configurationDisplayName("Minhas metas")
      .description("A meta em andamento e quantos dias já foram cumpridos.")
      .supportedFamilies([.systemSmall, .systemMedium])
  }
}
