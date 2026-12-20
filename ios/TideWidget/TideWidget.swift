import SwiftUI
import WidgetKit

struct Today: TimelineEntry { let date: Date }
struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Today { Today(date: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (Today) -> Void) { completion(placeholder(in: context)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Today>) -> Void) {
        let next = Calendar.current.startOfDay(for: Date().addingTimeInterval(86400))
        completion(Timeline(entries: [placeholder(in: context)], policy: .after(next)))
    }
}
struct Content: View {
    @Environment(\.widgetFamily) var family
    let entry: Today
    var body: some View {
        if #available(iOSApplicationExtension 17.0, *) {
            panel.containerBackground(for: .widget) { Color(red:0.87,green:0.96,blue:0.93) }
        } else { panel.padding() }
    }
    @ViewBuilder var panel: some View {
        if #available(iOSApplicationExtension 16.0, *), family == .accessoryRectangular {
            Label("今日用药", systemImage: "pills").widgetURL(URL(string:"xiaomantide://open/medicine"))
        } else {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Label("小满孕记", systemImage:"sun.horizon.fill").font(.headline)
                    Spacer()
                    Text(entry.date,style:.date).font(.caption)
                }
                HStack {
                    Link("今日用药", destination: URL(string:"xiaomantide://open/medicine")!)
                    Spacer()
                    Link("数胎动", destination: URL(string:"xiaomantide://open/tools/kicks")!)
                    Spacer()
                    Link("产检", destination: URL(string:"xiaomantide://open/checkups")!)
                }.font(.headline)
            }.foregroundColor(Color(red:0.03,green:0.37,blue:0.35))
        }
    }
}
@main
struct TideWidget: Widget {
    var families: [WidgetFamily] {
        if #available(iOSApplicationExtension 16.0, *) { return [.systemMedium,.accessoryRectangular] }
        return [.systemMedium]
    }
    var body: some WidgetConfiguration {
        StaticConfiguration(kind:"Tide",provider:Provider()) { Content(entry:$0) }
        .configurationDisplayName("小满孕记").description("快速打开常用记录，不显示个人档案。").supportedFamilies(families)
    }
}
