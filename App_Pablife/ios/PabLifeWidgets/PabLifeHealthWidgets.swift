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
  let goalId: String?
  let goalDoneDay: String?
  let moodToday: String?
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
      goalId: d?.string(forKey: "pab_goal_id"),
      goalDoneDay: d?.string(forKey: "pab_goal_done_day"),
      moodToday: d?.string(forKey: "pab_mood_today"),
      d: d
    )
  }

  func daysSincePeriod(_ now: Date) -> Int? {
    guard let last = lastPeriod else { return nil }
    let cal = Calendar.current
    let n = cal.dateComponents([.day], from: cal.startOfDay(for: last), to: cal.startOfDay(for: now)).day ?? -1
    return n < 0 ? nil : n
  }

  static func dayKey(_ date: Date) -> String {
    let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
  }

  /// Humor registrado hoje, se houver.
  func todayMood(_ now: Date) -> String? {
    guard let raw = moodToday else { return nil }
    let parts = raw.split(separator: "|", maxSplits: 1).map(String.init)
    return parts.count == 2 && parts[0] == HealthData.dayKey(now) ? parts[1] : nil
  }

  func goalDoneToday(_ now: Date) -> Bool {
    guard let id = goalId else { return false }
    return goalDoneDay == "\(id)|\(HealthData.dayKey(now))"
  }

  func pabiImage(_ name: String) -> UIImage? {
    guard let path = d?.string(forKey: "pab_pabi_\(name)") else { return nil }
    return UIImage(contentsOfFile: path)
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

/// Fases do ciclo, com as mesmas contas do app (estimativas).
enum CyclePhase {
  case menstrual, fertile, ovulation, follicular, luteal

  static func of(day: Int, length: Int) -> CyclePhase {
    let ov = length - 14
    if day <= 5 { return .menstrual }
    if day == ov { return .ovulation }
    if day >= ov - 5 && day <= ov + 1 { return .fertile }
    return day < ov ? .follicular : .luteal
  }

  var title: String {
    switch self {
    case .menstrual: return "Fase menstrual"
    case .fertile: return "Janela fértil estimada"
    case .ovulation: return "Ovulação estimada"
    case .follicular: return "Fase folicular"
    case .luteal: return "Fase lútea"
    }
  }

  var color: Color? {
    switch self {
    case .menstrual: return Color(red: 1, green: 142 / 255, blue: 207 / 255)
    case .fertile: return Color(red: 185 / 255, green: 179 / 255, blue: 1)
    case .ovulation: return Color(red: 141 / 255, green: 132 / 255, blue: 240 / 255)
    default: return nil
    }
  }
}

private let monthNames = ["jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez"]

private func shortDay(_ d: Date) -> String {
  let c = Calendar.current.dateComponents([.day, .month], from: d)
  return "\(c.day ?? 1) \(monthNames[(c.month ?? 1) - 1])"
}

/// Ciclo maior: fase, próxima menstruação e janela fértil; no tamanho
/// grande, também as próximas 4 semanas com as fases.
struct CycleDetails: View {
  let large: Bool
  let now: Date
  let elapsed: Int
  let length: Int

  var body: some View {
    let cal = Calendar.current
    let today = cal.startOfDay(for: now)
    let day = elapsed % length + 1
    let next = length - elapsed % length
    let nextDate = cal.date(byAdding: .day, value: next, to: today) ?? today
    let ov = cal.date(byAdding: .day, value: -14, to: nextDate) ?? today
    let fertileStart = cal.date(byAdding: .day, value: -5, to: ov) ?? today
    let fertileEnd = cal.date(byAdding: .day, value: 1, to: ov) ?? today
    let phase = CyclePhase.of(day: day, length: length)

    return VStack(alignment: .leading, spacing: 8) {
      Text("Meu ciclo").font(.caption.bold()).foregroundColor(roseText)
      HStack(alignment: .top, spacing: 12) {
        VStack(alignment: .leading, spacing: 2) {
          Text("Dia \(day)").font(.system(size: 30, weight: .bold)).foregroundColor(plum)
          Text("de \(length) · \(phase.title)").font(.caption).foregroundColor(plumSoft).lineLimit(2)
        }
        Spacer(minLength: 0)
        VStack(alignment: .leading, spacing: 6) {
          VStack(alignment: .leading, spacing: 0) {
            Text("Próxima menstruação").font(.caption2).foregroundColor(plumSoft)
            Text("\(shortDay(nextDate)) · \(next == 1 ? "amanhã" : "em \(next) dias")")
              .font(.caption.bold()).foregroundColor(plum)
          }
          VStack(alignment: .leading, spacing: 0) {
            Text("Janela fértil").font(.caption2).foregroundColor(plumSoft)
            Text("\(shortDay(fertileStart)) a \(shortDay(fertileEnd))").font(.caption.bold()).foregroundColor(plum)
          }
        }
      }
      Bar(fraction: Double(day) / Double(length), fill: pinkBar, track: pinkBar.opacity(0.3))
      if large {
        CycleCalendar(today: today, elapsed: elapsed, length: length)
      }
      Text("Estimativas a partir dos seus registros.").font(.system(size: 9)).foregroundColor(plumSoft)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }
}

/// 4 semanas (começando na segunda desta semana) com as fases coloridas.
struct CycleCalendar: View {
  let today: Date
  let elapsed: Int
  let length: Int

  var body: some View {
    let cal = Calendar.current
    let weekday = cal.component(.weekday, from: today)  // 1 = domingo
    let back = (weekday + 5) % 7  // dias desde a segunda
    let start = cal.date(byAdding: .day, value: -back, to: today) ?? today
    let headers = ["S", "T", "Q", "Q", "S", "S", "D"]

    return VStack(spacing: 4) {
      HStack(spacing: 4) {
        ForEach(0..<7, id: \.self) { i in
          Text(headers[i]).font(.system(size: 9, weight: .bold)).foregroundColor(plumSoft).frame(maxWidth: .infinity)
        }
      }
      ForEach(0..<4, id: \.self) { w in
        HStack(spacing: 4) {
          ForEach(0..<7, id: \.self) { i in
            let offset = w * 7 + i - back
            let date = cal.date(byAdding: .day, value: w * 7 + i, to: start) ?? start
            let e = elapsed + offset
            let phase: CyclePhase? = e < 0 ? nil : CyclePhase.of(day: e % length + 1, length: length)
            let isToday = offset == 0
            Text("\(cal.component(.day, from: date))")
              .font(.system(size: 11, weight: isToday ? .heavy : .regular))
              .foregroundColor(plum)
              .frame(maxWidth: .infinity, minHeight: 20)
              .background(
                RoundedRectangle(cornerRadius: 6).fill(phase?.color ?? Color.white.opacity(0.5))
              )
              .overlay(
                RoundedRectangle(cornerRadius: 6).stroke(isToday ? plum : Color.clear, lineWidth: 1.5)
              )
          }
        }
      }
      HStack(spacing: 10) {
        legend(CyclePhase.menstrual.color!, "Menstruação")
        legend(CyclePhase.fertile.color!, "Fértil")
        legend(CyclePhase.ovulation.color!, "Ovulação")
      }
    }
  }

  func legend(_ color: Color, _ text: String) -> some View {
    HStack(spacing: 3) {
      Circle().fill(color).frame(width: 7, height: 7)
      Text(text).font(.system(size: 9)).foregroundColor(plumSoft)
    }
  }
}

struct CycleView: View {
  @Environment(\.widgetFamily) var family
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
      } else if family != .systemSmall {
        CycleDetails(large: family == .systemLarge, now: entry.date, elapsed: elapsed!, length: d.cycleLength)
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
      .description("Dia do ciclo, fase, próxima menstruação e janela fértil. Começa no modo discreto.")
      .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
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
  @Environment(\.widgetFamily) var family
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
          if family != .systemSmall, let id = d.goalId {
            if d.goalDoneToday(entry.date) {
              Text("Feito hoje ✓").font(.caption.bold()).foregroundColor(accent)
            } else if let enc = id.addingPercentEncoding(withAllowedCharacters: .alphanumerics),
              let url = URL(string: "pablife://widget?homeWidget&abrir=meta_hoje&id=\(enc)")
            {
              Link(destination: url) {
                Text("Marcar hoje").font(.caption.bold()).foregroundColor(ink)
                  .padding(.horizontal, 12).padding(.vertical, 5)
                  .background(Capsule().fill(accent))
              }
            }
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

// MARK: - Como estou hoje (PABI)

private struct MoodFace {
  let label: String
  let emoji: String
  let color: Color
}

private let moodFaces: [MoodFace] = [
  MoodFace(label: "Bem", emoji: "🙂", color: accent),
  MoodFace(label: "Cansada", emoji: "😴", color: Color(red: 185 / 255, green: 179 / 255, blue: 1)),
  MoodFace(label: "Sensível", emoji: "🥺", color: Color(red: 1, green: 142 / 255, blue: 207 / 255)),
  MoodFace(label: "Triste", emoji: "😢", color: Color(red: 213 / 255, green: 222 / 255, blue: 222 / 255)),
]

/// Nome do arquivo da PABI de cada humor (sem acento).
private func pabiFile(_ label: String?) -> String {
  switch label {
  case "Bem": return "bem"
  case "Cansada": return "cansada"
  case "Sensível": return "sensivel"
  case "Triste": return "triste"
  default: return "feliz"
  }
}

private func faceURL(_ label: String) -> URL {
  let enc = label.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? label
  return URL(string: "pablife://widget?homeWidget&abrir=humor&valor=\(enc)")!
}

struct MoodView: View {
  @Environment(\.widgetFamily) var family
  let entry: HealthEntry

  var body: some View {
    let d = entry.data
    let today = d.todayMood(entry.date)
    let canPick = d.logged && d.trail != nil && !d.discreet
    let message: String
    if !d.logged {
      message = "Entre no PabLife"
    } else if d.trail == nil {
      message = "Ative a Saúde da Mulher para registrar"
    } else if d.discreet || family == .systemSmall {
      message = "Toque para contar"
    } else if let t = today {
      message = "Hoje: \(t)"
    } else {
      message = "Toque em um rosto"
    }
    let target = !d.logged ? "inicio" : d.trail == nil ? "saude" : "humor"
    let size: CGFloat = family == .systemSmall ? 64 : 76

    return HStack(spacing: 10) {
      if let img = d.pabiImage(pabiFile(today)) {
        Image(uiImage: img).resizable().scaledToFit().frame(width: size, height: size)
      }
      VStack(alignment: .leading, spacing: 6) {
        if family != .systemSmall {
          Text("Como você está hoje?").font(.system(size: 15, weight: .bold)).foregroundColor(ink)
        }
        if canPick && family != .systemSmall {
          HStack(spacing: 6) {
            ForEach(moodFaces, id: \.label) { face in
              Link(destination: faceURL(face.label)) {
                VStack(spacing: 2) {
                  Text(face.emoji).font(.system(size: 18))
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(face.color))
                  Text(face.label).font(.system(size: 9)).foregroundColor(.gray)
                }
              }
            }
          }
        }
        Text(message).font(.caption.bold()).foregroundColor(ink)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .pabFill(.white)
    .widgetURL(openURL(target))
  }
}

struct MoodWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "PabLifeHumor", provider: HealthProvider()) { MoodView(entry: $0) }
      .configurationDisplayName("Como estou hoje")
      .description("A PABI pergunta como você está. Toque em um rosto para registrar.")
      .supportedFamilies([.systemSmall, .systemMedium])
  }
}
