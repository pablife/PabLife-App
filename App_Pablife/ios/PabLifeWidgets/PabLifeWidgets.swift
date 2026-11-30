import SwiftUI
import WidgetKit

// Widgets da PabLife na tela do iPhone. Os dados vêm do app pelo grupo
// "group.com.pablife.pablifeapp" (home_widget). Os textos de data são
// montados aqui, para não ficarem velhos.

private let appGroup = "group.com.pablife.pablifeapp"
private let ink = Color(red: 5 / 255, green: 47 / 255, blue: 51 / 255)
private let tile = Color(red: 11 / 255, green: 66 / 255, blue: 72 / 255)
private let accent = Color(red: 19 / 255, green: 184 / 255, blue: 178 / 255)
private let onInk = Color(red: 251 / 255, green: 250 / 255, blue: 252 / 255)
private let onInkSoft = Color(red: 157 / 255, green: 227 / 255, blue: 224 / 255)
private let pink = Color(red: 1, green: 142 / 255, blue: 207 / 255)

private func link(_ target: String, id: String? = nil) -> URL {
  var s = "pablife://widget?homeWidget&abrir=\(target)"
  if let id = id, let enc = id.addingPercentEncoding(withAllowedCharacters: .alphanumerics) {
    s += "&id=\(enc)"
  }
  return URL(string: s)!
}

extension View {
  @ViewBuilder
  func pabBackground() -> some View {
    if #available(iOS 17.0, *) {
      containerBackground(for: .widget) { ink }
    } else {
      background(ink)
    }
  }
}

// MARK: - Próxima consulta

struct NextData {
  let logged: Bool
  let discreet: Bool
  let id: String?
  let start: Date?
  let area: String

  static func read() -> NextData {
    let d = UserDefaults(suiteName: appGroup)
    let ms = Double(d?.string(forKey: "pab_next_start_ms") ?? "")
    return NextData(
      logged: d?.string(forKey: "pab_logged") == "1",
      discreet: d?.string(forKey: "pab_discreet") == "1",
      id: d?.string(forKey: "pab_next_id"),
      start: ms.map { Date(timeIntervalSince1970: $0 / 1000) },
      area: d?.string(forKey: "pab_next_area") ?? "Consulta"
    )
  }
}

struct NextEntry: TimelineEntry {
  let date: Date
  let data: NextData
}

struct NextProvider: TimelineProvider {
  func placeholder(in context: Context) -> NextEntry {
    NextEntry(
      date: Date(),
      data: NextData(
        logged: true, discreet: false, id: "x",
        start: Date().addingTimeInterval(4 * 86400), area: "Psicologia"))
  }

  func getSnapshot(in context: Context, completion: @escaping (NextEntry) -> Void) {
    completion(context.isPreview ? placeholder(in: context) : NextEntry(date: Date(), data: .read()))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<NextEntry>) -> Void) {
    let data = NextData.read()
    let now = Date()
    var dates = [now]
    // Redesenha a cada meia-noite (para "faltam N dias"), no início e uma
    // hora depois do início (quando a consulta sai do widget).
    if let start = data.start {
      let cal = Calendar.current
      var day = cal.startOfDay(for: now)
      while let next = cal.date(byAdding: .day, value: 1, to: day), next < start, dates.count < 30 {
        dates.append(next)
        day = next
      }
      for d in [start, start.addingTimeInterval(3600)] where d > now { dates.append(d) }
    }
    let entries = dates.map { NextEntry(date: $0, data: data) }
    completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(6 * 3600))))
  }
}

enum Fmt {
  static let days = ["Dom", "Seg", "Ter", "Qua", "Qui", "Sex", "Sáb"]
  static let months = ["jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez"]

  static func day(_ d: Date) -> String {
    let c = Calendar.current.dateComponents([.weekday, .day, .month], from: d)
    return "\(days[(c.weekday ?? 1) - 1]), \(c.day ?? 1) \(months[(c.month ?? 1) - 1])"
  }

  static func hour(_ d: Date) -> String {
    let c = Calendar.current.dateComponents([.hour, .minute], from: d)
    let m = c.minute ?? 0
    return "\(c.hour ?? 0)h" + (m == 0 ? "" : String(format: "%02d", m))
  }

  static func countdown(_ start: Date, now: Date) -> String {
    if now >= start { return "agora" }
    let cal = Calendar.current
    let n = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: start)).day ?? 0
    switch n {
    case 0: return "hoje"
    case 1: return "amanhã"
    default: return "faltam \(n) dias"
    }
  }
}

struct NextView: View {
  @Environment(\.widgetFamily) var family
  let entry: NextEntry

  struct Content {
    let title: String
    let subtitle: String
    let showButton: Bool
    let url: URL
  }

  func content() -> Content {
    let d = entry.data
    guard d.logged else {
      return Content(
        title: "Entre no PabLife", subtitle: "para ver sua próxima consulta",
        showButton: false, url: link("inicio"))
    }
    guard let start = d.start, let id = d.id, entry.date <= start.addingTimeInterval(3600) else {
      return Content(
        title: "Nenhuma consulta marcada", subtitle: "Toque para agendar",
        showButton: false, url: link("agendar"))
    }
    if d.discreet {
      return Content(
        title: Fmt.day(start), subtitle: "Você tem um compromisso",
        showButton: false, url: link("consulta", id: id))
    }
    return Content(
      title: "\(Fmt.day(start)) · \(Fmt.hour(start))",
      subtitle: "\(d.area) · \(Fmt.countdown(start, now: entry.date))",
      showButton: family != .systemSmall,
      url: link("consulta", id: id))
  }

  var body: some View {
    let c = content()
    let title = c.title
    let subtitle = c.subtitle
    let showButton = c.showButton
    let url = c.url

    return VStack(alignment: .leading, spacing: 4) {
      Text("Próxima consulta").font(.caption).foregroundColor(accent)
      Spacer(minLength: 4)
      Text(title).font(.system(size: family == .systemSmall ? 17 : 20, weight: .bold))
        .foregroundColor(onInk).lineLimit(2).minimumScaleFactor(0.8)
      Text(subtitle).font(.caption).foregroundColor(onInkSoft).lineLimit(2)
      if showButton {
        Text("Ver consulta").font(.caption.bold()).foregroundColor(ink)
          .padding(.horizontal, 12).padding(.vertical, 5)
          .background(Capsule().fill(accent)).padding(.top, 6)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .pabBackground()
    .widgetURL(url)
  }
}

struct NextConsultationWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "PabLifeProximaConsulta", provider: NextProvider()) { entry in
      NextView(entry: entry)
    }
    .configurationDisplayName("Próxima consulta")
    .description("Dia, hora e área da sua próxima consulta.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}

// MARK: - Atalhos rápidos

struct SimpleEntry: TimelineEntry { let date: Date }

struct SimpleProvider: TimelineProvider {
  func placeholder(in context: Context) -> SimpleEntry { SimpleEntry(date: Date()) }
  func getSnapshot(in context: Context, completion: @escaping (SimpleEntry) -> Void) {
    completion(SimpleEntry(date: Date()))
  }
  func getTimeline(in context: Context, completion: @escaping (Timeline<SimpleEntry>) -> Void) {
    completion(Timeline(entries: [SimpleEntry(date: Date())], policy: .never))
  }
}

struct ShortcutTile: View {
  let icon: String
  let label: String
  let color: Color
  let target: String

  var body: some View {
    Link(destination: link(target)) {
      VStack(spacing: 6) {
        Image(systemName: icon).font(.system(size: 22, weight: .semibold)).foregroundColor(color)
        Text(label).font(.caption.bold()).foregroundColor(onInk)
          .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(RoundedRectangle(cornerRadius: 16).fill(tile))
    }
  }
}

struct ShortcutsView: View {
  var body: some View {
    HStack(spacing: 8) {
      ShortcutTile(icon: "text.bubble", label: "Meu diário", color: onInkSoft, target: "diario")
      ShortcutTile(icon: "calendar.badge.plus", label: "Agendar", color: onInkSoft, target: "agendar")
      ShortcutTile(icon: "heart", label: "Saúde da Mulher", color: pink, target: "saude")
    }
    .pabBackground()
  }
}

struct ShortcutsWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "PabLifeAtalhos", provider: SimpleProvider()) { _ in
      ShortcutsView()
    }
    .configurationDisplayName("Atalhos PabLife")
    .description("Meu diário, Agendar e Saúde da Mulher.")
    .supportedFamilies([.systemMedium])
  }
}

@main
struct PabLifeWidgetsBundle: WidgetBundle {
  var body: some Widget {
    NextConsultationWidget()
    ShortcutsWidget()
    CycleWidget()
    PregnancyWidget()
    GoalsWidget()
    MoodWidget()
  }
}
