import AppIntents
import SwiftUI
import WidgetKit

private let rupopiAppGroupId = "group.com.sakuflow.sakuflow"

private enum RupopiWidgetKeys {
    static let pokeStep = "rupopi_widget_poke_step"
    static let localHide = "rupopi_widget_local_hide_balance"
    static let darkTheme = "rupopi_widget_dark_theme"
    static let goalIndex = "rupopi_widget_goal_index"
}

// MARK: - Interactive iOS 17+ Widget AppIntents

@available(iOSApplicationExtension 17.0, *)
struct PokeRupiWidgetIntent: AppIntent {
    static var title: LocalizedStringResource = "Colek Maskot Rupi"

    func perform() async throws -> some IntentResult {
        let defaults = UserDefaults(suiteName: rupopiAppGroupId)
        let next = ((defaults?.integer(forKey: RupopiWidgetKeys.pokeStep) ?? 0) + 1) % 4
        defaults?.set(next, forKey: RupopiWidgetKeys.pokeStep)
        WidgetCenter.shared.reloadTimelines(ofKind: "RupopiStreakWidget")
        return .result()
    }
}

@available(iOSApplicationExtension 17.0, *)
struct ToggleWidgetPrivacyIntent: AppIntent {
    static var title: LocalizedStringResource = "Sembunyikan atau Tampilkan Saldo"

    func perform() async throws -> some IntentResult {
        let defaults = UserDefaults(suiteName: rupopiAppGroupId)
        let current = defaults?.bool(forKey: RupopiWidgetKeys.localHide) ?? false
        defaults?.set(!current, forKey: RupopiWidgetKeys.localHide)
        WidgetCenter.shared.reloadTimelines(ofKind: "RupopiQuickSummaryWidget")
        WidgetCenter.shared.reloadTimelines(ofKind: "RupopiGoalsBillsWidget")
        return .result()
    }
}

@available(iOSApplicationExtension 17.0, *)
struct ToggleWidgetThemeIntent: AppIntent {
    static var title: LocalizedStringResource = "Ganti Tema Widget"

    func perform() async throws -> some IntentResult {
        let defaults = UserDefaults(suiteName: rupopiAppGroupId)
        let current = defaults?.bool(forKey: RupopiWidgetKeys.darkTheme) ?? false
        defaults?.set(!current, forKey: RupopiWidgetKeys.darkTheme)
        WidgetCenter.shared.reloadTimelines(ofKind: "RupopiQuickSummaryWidget")
        WidgetCenter.shared.reloadTimelines(ofKind: "RupopiGoalsBillsWidget")
        return .result()
    }
}

@available(iOSApplicationExtension 17.0, *)
struct CycleSavingsGoalIntent: AppIntent {
    static var title: LocalizedStringResource = "Ganti Target Tabungan"

    func perform() async throws -> some IntentResult {
        let defaults = UserDefaults(suiteName: rupopiAppGroupId)
        let goals = RupopiWidgetGoalSlice.parse(from: defaults?.string(forKey: "rupopi_savings_goals_json"))
        if goals.count > 1 {
            let current = defaults?.integer(forKey: RupopiWidgetKeys.goalIndex) ?? 0
            defaults?.set((current + 1) % goals.count, forKey: RupopiWidgetKeys.goalIndex)
        }
        WidgetCenter.shared.reloadTimelines(ofKind: "RupopiGoalsBillsWidget")
        return .result()
    }
}

// MARK: - Shared Snapshot Entry

struct RupopiWidgetGoalSlice: Decodable {
    let title: String
    let pct: Int
    let collected: String
    let target: String

    static func parse(from raw: String?) -> [RupopiWidgetGoalSlice] {
        guard let raw, let data = raw.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([RupopiWidgetGoalSlice].self, from: data),
              !decoded.isEmpty else {
            return []
        }
        return decoded
    }
}

struct RupopiWidgetEntry: TimelineEntry {
    let date: Date
    let userName: String
    let hideBalance: Bool
    let isDarkTheme: Bool
    let pokeStep: Int
    let goalIndex: Int

    let totalBalanceText: String
    let safeToSpendText: String
    let monthlyExpenseText: String
    let voucherSavingsText: String

    let streakDays: Int
    let streakStatus: String
    let streakLoggedToday: Bool
    let streakHeadline: String
    let streakTagline: String
    let streakWideTagline: String
    let streakDaysMask: String
    let streakDayLabels: [String]

    let hasSavingsGoal: Bool
    let savingsGoals: [RupopiWidgetGoalSlice]
    let fallbackSavingsTitle: String
    let fallbackSavingsPct: Int
    let fallbackSavingsCollected: String
    let fallbackSavingsTarget: String

    let hasUpcomingBill: Bool
    let billTitle: String
    let billDueText: String
    let billIsUrgent: Bool

    let hasBudgets: Bool
    let budgetUsedPct: Int
    let budgetTitleText: String
    let budgetSubtitleText: String
    let budgetIsWarning: Bool

    var activeGoal: RupopiWidgetGoalSlice {
        if !savingsGoals.isEmpty {
            let idx = max(0, min(goalIndex, savingsGoals.count - 1))
            return savingsGoals[idx]
        }
        return RupopiWidgetGoalSlice(
            title: fallbackSavingsTitle,
            pct: fallbackSavingsPct,
            collected: fallbackSavingsCollected,
            target: fallbackSavingsTarget
        )
    }

    var effectiveBalanceText: String {
        hideBalance ? "Rp ------" : totalBalanceText
    }

    var effectiveExpenseText: String {
        hideBalance ? "Mode privasi aktif" : monthlyExpenseText
    }

    var effectiveHeroBadgeText: String {
        if hideBalance { return "Saldo disembunyikan" }
        return voucherSavingsText.isEmpty ? safeToSpendText : voucherSavingsText
    }

    static func load(date: Date = Date()) -> RupopiWidgetEntry {
        let defaults = UserDefaults(suiteName: rupopiAppGroupId)
        let globalHidden = defaults?.bool(forKey: "rupopi_hide_balance") ?? false
        let localHidden = defaults?.bool(forKey: RupopiWidgetKeys.localHide) ?? false
        let rawLabels = defaults?.string(forKey: "rupopi_streak_day_labels") ?? "Jm,Sb,Mg,Sn,Sl"
        let labels = rawLabels.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }
        let safeLabels = labels.count == 5 ? labels : ["Jm", "Sb", "Mg", "Sn", "Sl"]
        let compactTagline = defaults?.string(forKey: "rupopi_streak_tagline") ?? "Yuk mulai catat!"

        return RupopiWidgetEntry(
            date: date,
            userName: defaults?.string(forKey: "rupopi_user_name") ?? "Kamu",
            hideBalance: globalHidden || localHidden,
            isDarkTheme: defaults?.bool(forKey: RupopiWidgetKeys.darkTheme) ?? false,
            pokeStep: defaults?.integer(forKey: RupopiWidgetKeys.pokeStep) ?? 0,
            goalIndex: defaults?.integer(forKey: RupopiWidgetKeys.goalIndex) ?? 0,
            totalBalanceText: defaults?.string(forKey: "rupopi_total_balance_text") ?? "Rp 0",
            safeToSpendText: defaults?.string(forKey: "rupopi_safe_to_spend_text") ?? "Rupopi",
            monthlyExpenseText: defaults?.string(forKey: "rupopi_monthly_expense_text") ?? "Keluar Rp 0",
            voucherSavingsText: defaults?.string(forKey: "rupopi_voucher_savings_text") ?? "",
            streakDays: defaults?.integer(forKey: "rupopi_streak_days") ?? 0,
            streakStatus: defaults?.string(forKey: "rupopi_streak_status") ?? "freshStart",
            streakLoggedToday: defaults?.bool(forKey: "rupopi_streak_logged_today") ?? false,
            streakHeadline: defaults?.string(forKey: "rupopi_streak_headline") ?? "0 Hari",
            streakTagline: compactTagline,
            streakWideTagline: defaults?.string(forKey: "rupopi_streak_wide_tagline") ?? compactTagline,
            streakDaysMask: defaults?.string(forKey: "rupopi_streak_days_mask") ?? "00000",
            streakDayLabels: safeLabels,
            hasSavingsGoal: defaults?.bool(forKey: "rupopi_savings_has_goal") ?? false,
            savingsGoals: RupopiWidgetGoalSlice.parse(from: defaults?.string(forKey: "rupopi_savings_goals_json")),
            fallbackSavingsTitle: defaults?.string(forKey: "rupopi_savings_title") ?? "Belum ada target",
            fallbackSavingsPct: min(max(defaults?.integer(forKey: "rupopi_savings_progress_pct") ?? 0, 0), 100),
            fallbackSavingsCollected: defaults?.string(forKey: "rupopi_savings_collected_text") ?? "Rp 0",
            fallbackSavingsTarget: defaults?.string(forKey: "rupopi_savings_target_text") ?? "Buat target di Rupopi",
            hasUpcomingBill: defaults?.bool(forKey: "rupopi_bill_has_upcoming") ?? false,
            billTitle: defaults?.string(forKey: "rupopi_bill_title") ?? "Tagihan",
            billDueText: defaults?.string(forKey: "rupopi_bill_due_text") ?? "Semua tagihan aman",
            billIsUrgent: defaults?.bool(forKey: "rupopi_bill_is_urgent") ?? false,
            hasBudgets: defaults?.bool(forKey: "rupopi_budget_has_items") ?? false,
            budgetUsedPct: min(max(defaults?.integer(forKey: "rupopi_budget_used_pct") ?? 0, 0), 100),
            budgetTitleText: defaults?.string(forKey: "rupopi_budget_title_text") ?? "Budget",
            budgetSubtitleText: defaults?.string(forKey: "rupopi_budget_subtitle_text") ?? "Atur limit bulan ini",
            budgetIsWarning: defaults?.bool(forKey: "rupopi_budget_is_warning") ?? false
        )
    }

    static var preview: RupopiWidgetEntry {
        RupopiWidgetEntry(
            date: Date(),
            userName: "Abin",
            hideBalance: false,
            isDarkTheme: false,
            pokeStep: 0,
            goalIndex: 0,
            totalBalanceText: "Rp 2.450.000",
            safeToSpendText: "Sisa aman Rp 820rb",
            monthlyExpenseText: "Keluar Rp 1,1jt",
            voucherSavingsText: "Hemat Rp 248rb",
            streakDays: 5,
            streakStatus: "onFire",
            streakLoggedToday: true,
            streakHeadline: "5 Hari",
            streakTagline: "Hari ini aman!",
            streakWideTagline: "Mantap! Catatan hari ini sudah aman!",
            streakDaysMask: "11001",
            streakDayLabels: ["Jm", "Sb", "Mg", "Sn", "Sl"],
            hasSavingsGoal: true,
            savingsGoals: [
                RupopiWidgetGoalSlice(title: "Dana Darurat", pct: 68, collected: "Rp 3,4jt", target: "dari Rp 5jt"),
                RupopiWidgetGoalSlice(title: "Ke Bandung", pct: 40, collected: "Rp 800rb", target: "dari Rp 2jt"),
            ],
            fallbackSavingsTitle: "Dana Darurat",
            fallbackSavingsPct: 68,
            fallbackSavingsCollected: "Rp 3,4jt",
            fallbackSavingsTarget: "dari Rp 5jt",
            hasUpcomingBill: true,
            billTitle: "Listrik & Air",
            billDueText: "2 hari lagi - Rp 350rb",
            billIsUrgent: true,
            hasBudgets: true,
            budgetUsedPct: 48,
            budgetTitleText: "Budget",
            budgetSubtitleText: "48% dari Rp 4jt",
            budgetIsWarning: false
        )
    }
}

struct RupopiTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> RupopiWidgetEntry {
        .preview
    }

    func getSnapshot(in context: Context, completion: @escaping (RupopiWidgetEntry) -> Void) {
        completion(context.isPreview ? .preview : .load())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<RupopiWidgetEntry>) -> Void) {
        let now = Date()
        let entry = RupopiWidgetEntry.load(date: now)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

// MARK: - Brand Colors & Helpers

private extension Color {
    static let rupopiInk = Color(red: 41 / 255, green: 34 / 255, blue: 46 / 255)
    static let rupopiCarbon = Color(red: 33 / 255, green: 27 / 255, blue: 37 / 255)
    static let rupopiCarbonTile = Color(red: 44 / 255, green: 36 / 255, blue: 50 / 255)
    static let rupopiCarbonDanger = Color(red: 51 / 255, green: 24 / 255, blue: 28 / 255)
    static let rupopiMuted = Color(red: 113 / 255, green: 104 / 255, blue: 120 / 255)
    static let rupopiMutedDark = Color(red: 185 / 255, green: 173 / 255, blue: 191 / 255)
    static let rupopiSoft = Color(red: 247 / 255, green: 245 / 255, blue: 242 / 255)
    static let rupopiBorder = Color(red: 236 / 255, green: 232 / 255, blue: 228 / 255)
    static let rupopiLime = Color(red: 255 / 255, green: 197 / 255, blue: 70 / 255)
    static let rupopiLimeSoft = Color(red: 255 / 255, green: 241 / 255, blue: 207 / 255)
    static let rupopiDanger = Color(red: 220 / 255, green: 38 / 255, blue: 38 / 255)
    static let rupopiDangerSoft = Color(red: 254 / 255, green: 242 / 255, blue: 242 / 255)
    static let rupopiWarning = Color(red: 217 / 255, green: 119 / 255, blue: 6 / 255)
}

private extension View {
    @ViewBuilder
    func rupopiWidgetBackground<Background: View>(@ViewBuilder _ background: () -> Background) -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            self.containerBackground(for: .widget) {
                background()
            }
        } else {
            self.background(background())
        }
    }
}

// MARK: - Expressive Vector Rupi Mascot (4 Moods)

struct RupiWidgetMascotView: View {
    let status: String
    let poked: Bool

    private var effectiveMood: String {
        poked ? "onFire" : status
    }

    var body: some View {
        Canvas { ctx, size in
            let scale = min(size.width / 176.0, size.height / 154.0)
            let ox = (size.width - 176.0 * scale) * 0.5
            let oy = (size.height - 154.0 * scale) * 0.5

            ctx.translateBy(x: ox, y: oy)
            ctx.scaleBy(x: scale, y: scale)

            let banknoteBlue = Color(red: 65 / 255, green: 202 / 255, blue: 250 / 255)
            let banknoteDot = Color(red: 170 / 255, green: 232 / 255, blue: 255 / 255)
            let walletGold = Color(red: 1.0, green: 197 / 255, blue: 70 / 255)
            let cream = Color(red: 251 / 255, green: 242 / 255, blue: 226 / 255)
            let plumInk = Color(red: 41 / 255, green: 34 / 255, blue: 46 / 255)
            let blushPeach = Color(red: 1.0, green: 154 / 255, blue: 123 / 255)
            let sleepLavender = Color(red: 167 / 255, green: 139 / 255, blue: 250 / 255)

            // Golden flame aura behind Rupi on fire
            if effectiveMood == "onFire" {
                var aura = Path()
                aura.move(to: CGPoint(x: 108, y: 8))
                aura.addCurve(to: CGPoint(x: 104, y: 132), control1: CGPoint(x: 148, y: 38), control2: CGPoint(x: 158, y: 92))
                aura.addCurve(to: CGPoint(x: 108, y: 8), control1: CGPoint(x: 50, y: 126), control2: CGPoint(x: 32, y: 74))
                aura.closeSubpath()
                ctx.fill(aura, with: .color(Color(red: 1.0, green: 225 / 255, blue: 77 / 255).opacity(0.32)))
            }

            // Left banknote ear
            var leftEar = Path()
            leftEar.move(to: CGPoint(x: 40.25, y: 53.76))
            leftEar.addCurve(to: CGPoint(x: 31.99, y: 13.22), control1: CGPoint(x: 33.04, y: 27.13), control2: CGPoint(x: 30.28, y: 13.62))
            leftEar.addCurve(to: CGPoint(x: 63.97, y: 0.45), control1: CGPoint(x: 33.79, y: 13.01), control2: CGPoint(x: 44.45, y: 8.76))
            leftEar.addCurve(to: CGPoint(x: 66.98, y: 3.0), control1: CGPoint(x: 65.87, y: -0.15), control2: CGPoint(x: 66.88, y: 0.7))
            leftEar.addCurve(to: CGPoint(x: 83.19, y: 52.26), control1: CGPoint(x: 70.58, y: 29.63), control2: CGPoint(x: 75.99, y: 46.05))
            leftEar.closeSubpath()
            ctx.fill(leftEar, with: .color(banknoteBlue))
            ctx.fill(Path(ellipseIn: CGRect(x: 55.41 - 11.86, y: 31.84 - 11.86, width: 23.72, height: 23.72)), with: .color(banknoteDot))

            // Right banknote ear
            var rightEar = Path()
            rightEar.move(to: CGPoint(x: 135.45, y: 53.76))
            rightEar.addCurve(to: CGPoint(x: 143.71, y: 13.22), control1: CGPoint(x: 142.66, y: 27.13), control2: CGPoint(x: 145.42, y: 13.62))
            rightEar.addCurve(to: CGPoint(x: 111.73, y: 0.45), control1: CGPoint(x: 141.91, y: 13.01), control2: CGPoint(x: 131.25, y: 8.76))
            rightEar.addCurve(to: CGPoint(x: 108.72, y: 3.0), control1: CGPoint(x: 109.83, y: -0.15), control2: CGPoint(x: 108.82, y: 0.7))
            rightEar.addCurve(to: CGPoint(x: 92.51, y: 52.26), control1: CGPoint(x: 105.12, y: 29.63), control2: CGPoint(x: 99.71, y: 46.05))
            rightEar.closeSubpath()
            ctx.fill(rightEar, with: .color(banknoteBlue))
            ctx.fill(Path(ellipseIn: CGRect(x: 120.29 - 11.86, y: 31.69 - 11.86, width: 23.72, height: 23.72)), with: .color(banknoteDot))

            // Plump wallet body
            var body = Path()
            body.move(to: CGPoint(x: 35.59, y: 49.71))
            body.addCurve(to: CGPoint(x: 140.41, y: 49.41), control1: CGPoint(x: 70.53, y: 51.01), control2: CGPoint(x: 105.47, y: 50.91))
            body.addCurve(to: CGPoint(x: 170.89, y: 70.28), control1: CGPoint(x: 156.43, y: 49.31), control2: CGPoint(x: 166.59, y: 56.26))
            body.addCurve(to: CGPoint(x: 171.19, y: 134.85), control1: CGPoint(x: 176.90, y: 93.86), control2: CGPoint(x: 178.25, y: 127.95))
            body.addCurve(to: CGPoint(x: 4.81, y: 134.70), control1: CGPoint(x: 150.77, y: 157.53), control2: CGPoint(x: 25.23, y: 160.23))
            body.addCurve(to: CGPoint(x: 5.41, y: 69.83), control1: CGPoint(x: -2.70, y: 125.54), control2: CGPoint(x: -0.45, y: 91.15))
            body.addCurve(to: CGPoint(x: 35.59, y: 49.71), control1: CGPoint(x: 9.91, y: 56.91), control2: CGPoint(x: 19.97, y: 50.21))
            body.closeSubpath()
            ctx.fill(body, with: .color(walletGold))

            // Seam + clasp
            var seam = Path()
            seam.move(to: CGPoint(x: 6.16, y: 66.08))
            seam.addLine(to: CGPoint(x: 88.0, y: 92.66))
            seam.addLine(to: CGPoint(x: 169.24, y: 65.92))
            ctx.stroke(seam, with: .color(cream), style: StrokeStyle(lineWidth: 3.9, lineCap: .round, lineJoin: .round))

            var clasp = Path()
            clasp.move(to: CGPoint(x: 82.59, y: 81.99))
            clasp.addCurve(to: CGPoint(x: 93.41, y: 81.99), control1: CGPoint(x: 86.2, y: 81.59), control2: CGPoint(x: 89.8, y: 81.59))
            clasp.addLine(to: CGPoint(x: 95.66, y: 97.91))
            clasp.addCurve(to: CGPoint(x: 80.49, y: 97.91), control1: CGPoint(x: 90.55, y: 98.71), control2: CGPoint(x: 85.5, y: 98.71))
            clasp.closeSubpath()
            ctx.fill(clasp, with: .color(cream))

            // Eyes & Mouth by mood
            func drawStar(cx: CGFloat, cy: CGFloat, r: CGFloat) {
                var star = Path()
                star.move(to: CGPoint(x: cx, y: cy - r))
                star.addQuadCurve(to: CGPoint(x: cx + r, y: cy), control: CGPoint(x: cx, y: cy))
                star.addQuadCurve(to: CGPoint(x: cx, y: cy + r), control: CGPoint(x: cx, y: cy))
                star.addQuadCurve(to: CGPoint(x: cx - r, y: cy), control: CGPoint(x: cx, y: cy))
                star.addQuadCurve(to: CGPoint(x: cx, y: cy - r), control: CGPoint(x: cx, y: cy))
                star.closeSubpath()
                ctx.fill(star, with: .color(cream))
            }

            func drawOpenEye(cx: CGFloat, cy: CGFloat, starry: Bool, cautious: Bool) {
                ctx.fill(Path(ellipseIn: CGRect(x: cx - 17.12, y: cy - 17.12, width: 34.24, height: 34.24)), with: .color(cream))
                let ir: CGFloat = cautious ? 10.6 : 12.61
                ctx.fill(Path(ellipseIn: CGRect(x: cx - ir, y: cy + 0.45 - ir, width: ir * 2, height: ir * 2)), with: .color(plumInk))
                if starry {
                    drawStar(cx: cx, cy: cy + 0.45, r: 10.6)
                } else {
                    ctx.fill(Path(ellipseIn: CGRect(x: cx - 6.6, y: cy - 6.1, width: 5.6, height: 5.6)), with: .color(cream.opacity(0.92)))
                }
                ctx.fill(Path(ellipseIn: CGRect(x: cx - 18.47, y: 135.75 - 15.16, width: 36.94, height: 30.33)), with: .color(walletGold))
            }

            switch effectiveMood {
            case "broken":
                for cx in [56.61, 119.54] as [CGFloat] {
                    var lid = Path()
                    lid.move(to: CGPoint(x: cx - 13, y: 111.48))
                    lid.addQuadCurve(to: CGPoint(x: cx + 13, y: 111.48), control: CGPoint(x: cx, y: 122.48))
                    ctx.stroke(lid, with: .color(plumInk), style: StrokeStyle(lineWidth: 3.6, lineCap: .round))
                }
                ctx.fill(Path(ellipseIn: CGRect(x: 83, y: 121, width: 10, height: 12)), with: .color(plumInk))
                var bigZ = Path()
                bigZ.move(to: CGPoint(x: 144, y: 34))
                bigZ.addLine(to: CGPoint(x: 157, y: 34))
                bigZ.addLine(to: CGPoint(x: 144, y: 48))
                bigZ.addLine(to: CGPoint(x: 157, y: 48))
                ctx.stroke(bigZ, with: .color(sleepLavender), style: StrokeStyle(lineWidth: 3.0, lineCap: .round, lineJoin: .round))
                var smallZ = Path()
                smallZ.move(to: CGPoint(x: 131, y: 52))
                smallZ.addLine(to: CGPoint(x: 139, y: 52))
                smallZ.addLine(to: CGPoint(x: 131, y: 61))
                smallZ.addLine(to: CGPoint(x: 139, y: 61))
                ctx.stroke(smallZ, with: .color(sleepLavender), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))

            case "atRisk":
                drawOpenEye(cx: 56.61, cy: 112.48, starry: false, cautious: true)
                drawOpenEye(cx: 119.54, cy: 112.48, starry: false, cautious: true)
                var lb = Path()
                lb.move(to: CGPoint(x: 42.61, y: 95.48))
                lb.addLine(to: CGPoint(x: 66.61, y: 90.48))
                ctx.stroke(lb, with: .color(plumInk), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
                var rb = Path()
                rb.move(to: CGPoint(x: 109.54, y: 90.48))
                rb.addLine(to: CGPoint(x: 133.54, y: 95.48))
                ctx.stroke(rb, with: .color(plumInk), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
                var frown = Path()
                frown.move(to: CGPoint(x: 80, y: 129))
                frown.addQuadCurve(to: CGPoint(x: 96, y: 129), control: CGPoint(x: 88, y: 125.5))
                ctx.stroke(frown, with: .color(plumInk), style: StrokeStyle(lineWidth: 2.8, lineCap: .round))
                var drop = Path()
                drop.move(to: CGPoint(x: 151, y: 68))
                drop.addQuadCurve(to: CGPoint(x: 151, y: 84), control: CGPoint(x: 158, y: 79))
                drop.addQuadCurve(to: CGPoint(x: 151, y: 68), control: CGPoint(x: 144, y: 79))
                drop.closeSubpath()
                ctx.fill(drop, with: .color(banknoteBlue))

            case "freshStart":
                drawOpenEye(cx: 56.61, cy: 112.48, starry: true, cautious: false)
                ctx.fill(Path(ellipseIn: CGRect(x: 45.61, y: 124, width: 22, height: 9)), with: .color(blushPeach.opacity(0.45)))
                ctx.fill(Path(ellipseIn: CGRect(x: 107.54, y: 120, width: 24, height: 11)), with: .color(blushPeach.opacity(0.48)))
                var wink = Path()
                wink.move(to: CGPoint(x: 106.54, y: 115.48))
                wink.addQuadCurve(to: CGPoint(x: 132.54, y: 115.48), control: CGPoint(x: 119.54, y: 102.48))
                ctx.stroke(wink, with: .color(plumInk), style: StrokeStyle(lineWidth: 3.8, lineCap: .round))
                var grin = Path()
                grin.move(to: CGPoint(x: 77, y: 124))
                grin.addLine(to: CGPoint(x: 99, y: 124))
                grin.addQuadCurve(to: CGPoint(x: 88, y: 137), control: CGPoint(x: 98, y: 137))
                grin.addQuadCurve(to: CGPoint(x: 77, y: 124), control: CGPoint(x: 78, y: 137))
                grin.closeSubpath()
                ctx.fill(grin, with: .color(plumInk))
                ctx.fill(Path(ellipseIn: CGRect(x: 82.5, y: 130.8, width: 11, height: 5.5)), with: .color(blushPeach))

            default: // onFire / poked
                drawOpenEye(cx: 56.61, cy: 112.48, starry: true, cautious: false)
                drawOpenEye(cx: 119.54, cy: 112.48, starry: true, cautious: false)
                ctx.fill(Path(ellipseIn: CGRect(x: 45.61, y: 124, width: 22, height: 9)), with: .color(blushPeach.opacity(0.45)))
                ctx.fill(Path(ellipseIn: CGRect(x: 108.54, y: 124, width: 22, height: 9)), with: .color(blushPeach.opacity(0.45)))
                var grin = Path()
                grin.move(to: CGPoint(x: 77, y: 124))
                grin.addLine(to: CGPoint(x: 99, y: 124))
                grin.addQuadCurve(to: CGPoint(x: 88, y: 137), control: CGPoint(x: 98, y: 137))
                grin.addQuadCurve(to: CGPoint(x: 77, y: 124), control: CGPoint(x: 78, y: 137))
                grin.closeSubpath()
                ctx.fill(grin, with: .color(plumInk))
                ctx.fill(Path(ellipseIn: CGRect(x: 82.5, y: 130.8, width: 11, height: 5.5)), with: .color(blushPeach))
            }
        }
    }
}

// MARK: - 1. Streak & Maskot Rupi (Small 2x2 AND Medium 4x2 Panjang!)

struct RupopiStreakWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: RupopiWidgetEntry

    private var gradientColors: [Color] {
        switch entry.streakStatus {
        case "onFire":
            return [Color(red: 1.0, green: 109 / 255, blue: 0), Color(red: 1.0, green: 143 / 255, blue: 0), Color(red: 1.0, green: 122 / 255, blue: 0)]
        case "atRisk":
            return [Color(red: 79 / 255, green: 22 / 255, blue: 16 / 255), Color(red: 123 / 255, green: 33 / 255, blue: 23 / 255), Color(red: 169 / 255, green: 47 / 255, blue: 30 / 255)]
        case "broken":
            return [Color(red: 43 / 255, green: 130 / 255, blue: 217 / 255), Color(red: 83 / 255, green: 164 / 255, blue: 240 / 255), Color(red: 131 / 255, green: 195 / 255, blue: 255 / 255)]
        default:
            return [Color(red: 131 / 255, green: 72 / 255, blue: 246 / 255), Color(red: 159 / 255, green: 102 / 255, blue: 1.0), Color(red: 116 / 255, green: 60 / 255, blue: 232 / 255)]
        }
    }

    private var titleColor: Color {
        entry.streakStatus == "atRisk" ? Color(red: 1.0, green: 155 / 255, blue: 141 / 255) : .white
    }

    private var checkIconColor: Color {
        switch entry.streakStatus {
        case "onFire": return Color(red: 1.0, green: 122 / 255, blue: 0)
        case "atRisk": return Color(red: 156 / 255, green: 37 / 255, blue: 24 / 255)
        case "broken": return Color(red: 43 / 255, green: 130 / 255, blue: 217 / 255)
        default: return Color(red: 124 / 255, green: 58 / 255, blue: 237 / 255)
        }
    }

    private var showWarningBadge: Bool {
        entry.streakStatus == "atRisk" || entry.streakStatus == "broken"
    }

    private var displayTagline: String {
        if entry.pokeStep > 0 {
            let pool = entry.streakLoggedToday
                ? ["Hehe makasih udah colek Rupi!", "Keuanganmu hari ini makin rapi!", "Pertahankan ritme hebatmu ya!"]
                : ["Hehe! Yuk catat 1 transaksi dulu!", "Rupi siap jagain streakmu!", "Cuma 5 detik buat catat transaksi!"]
            return pool[(entry.pokeStep - 1) % pool.count]
        }
        return family == .systemMedium ? entry.streakWideTagline : entry.streakTagline
    }

    private var tapUrl: URL? {
        URL(string: entry.streakLoggedToday ? "rupopi://widget/streak?homeWidget" : "rupopi://widget/catat?homeWidget")
    }

    @ViewBuilder
    private var interactiveMascot: some View {
        let size: CGSize = family == .systemMedium ? CGSize(width: 118, height: 104) : CGSize(width: 90, height: 80)
        let mascot = RupiWidgetMascotView(status: entry.streakStatus, poked: entry.pokeStep > 0)
            .frame(width: size.width, height: size.height)
            .rotationEffect(.degrees(entry.streakStatus == "onFire" ? -7 : entry.streakStatus == "atRisk" ? 4 : -4))

        if #available(iOSApplicationExtension 17.0, *) {
            Button(intent: PokeRupiWidgetIntent()) {
                mascot
            }
            .buttonStyle(.plain)
        } else {
            mascot
        }
    }

    private var flameBadge: some View {
        ZStack(alignment: .bottomTrailing) {
            Image(systemName: "flame.fill")
                .font(.system(size: family == .systemMedium ? 22 : 18, weight: .bold))
                .foregroundColor(entry.streakStatus == "onFire" ? Color(red: 1.0, green: 224 / 255, blue: 102 / 255) : titleColor)

            if showWarningBadge {
                Text("!")
                    .font(.system(size: 8, weight: .black))
                    .foregroundColor(.white)
                    .frame(width: 12, height: 12)
                    .background(Color.rupopiDanger)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.white, lineWidth: 1))
                    .offset(x: 3, y: 2)
            }
        }
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if entry.streakStatus == "broken" {
                Canvas { ctx, size in
                    var dune = Path()
                    dune.move(to: CGPoint(x: size.width * 0.35, y: size.height))
                    dune.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.62), control: CGPoint(x: size.width * 0.72, y: size.height * 0.56))
                    dune.addLine(to: CGPoint(x: size.width, y: size.height))
                    dune.closeSubpath()
                    ctx.fill(dune, with: .color(Color(red: 168 / 255, green: 84 / 255, blue: 32 / 255).opacity(0.85)))
                }
            }

            interactiveMascot
                .offset(x: family == .systemMedium ? 6 : 6, y: 6)

            if family == .systemMedium {
                mediumContent
            } else {
                smallContent
            }
        }
        .widgetURL(tapUrl)
        .rupopiWidgetBackground {
            LinearGradient(
                colors: gradientColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private var smallContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 5) {
                flameBadge
                Text(entry.streakHeadline)
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundColor(titleColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 4)
                if let url = URL(string: "rupopi://widget/catat?homeWidget") {
                    Link(destination: url) {
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 24, height: 24)
                            .background(Color.white.opacity(0.24))
                            .clipShape(Circle())
                    }
                }
            }

            Text(displayTagline)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white.opacity(0.92))
                .lineLimit(2)
                .padding(.top, 3)

            Spacer(minLength: 8)

            HStack(spacing: 3) {
                let chars = Array(entry.streakDaysMask.prefix(5))
                ForEach(0..<5, id: \.self) { idx in
                    let done = idx < chars.count && chars[idx] == "1"
                    let isToday = idx == 4
                    ZStack {
                        Circle()
                            .fill(done ? Color.white : Color.white.opacity(isToday ? 0.2 : 0.3))
                            .frame(width: 13, height: 13)
                            .overlay(
                                Circle()
                                    .stroke(Color.white.opacity(isToday && !done ? 0.9 : 0), lineWidth: 1.5)
                            )
                        if done {
                            Image(systemName: "checkmark")
                                .font(.system(size: 7.5, weight: .black))
                                .foregroundColor(checkIconColor)
                        }
                    }
                }
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var mediumContent: some View {
        ZStack(alignment: .topTrailing) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 6) {
                    flameBadge
                    Text(entry.streakHeadline)
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundColor(titleColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Spacer(minLength: 4)
                }
                .padding(.trailing, 86)

                Text(displayTagline)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.92))
                    .lineLimit(2)
                    .padding(.top, 3)
                    .padding(.trailing, 114)

                Spacer(minLength: 6)

                // 5-day connected checkmark bridge
                VStack(spacing: 4) {
                    HStack(spacing: 0) {
                        ForEach(0..<5, id: \.self) { idx in
                            Text(idx < entry.streakDayLabels.count ? entry.streakDayLabels[idx] : "-")
                                .font(.system(size: 10, weight: idx == 4 ? .heavy : .semibold))
                                .foregroundColor(.white.opacity(idx == 4 ? 1.0 : 0.85))
                                .frame(maxWidth: .infinity)
                        }
                    }

                    ZStack {
                        Capsule()
                            .fill(Color.white.opacity(0.26))
                            .frame(height: 7)
                            .padding(.horizontal, 12)

                        HStack(spacing: 0) {
                            let chars = Array(entry.streakDaysMask.prefix(5))
                            ForEach(0..<5, id: \.self) { idx in
                                let done = idx < chars.count && chars[idx] == "1"
                                let isToday = idx == 4
                                ZStack {
                                    Circle()
                                        .fill(done ? Color.white : Color.white.opacity(isToday ? 0.22 : 0.34))
                                        .frame(width: 22, height: 22)
                                        .overlay(
                                            Circle()
                                                .stroke(Color.white.opacity(isToday && !done ? 0.9 : 0), lineWidth: 1.8)
                                        )
                                    if done {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 11, weight: .black))
                                            .foregroundColor(checkIconColor)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }
                }
                .padding(.trailing, 114)
            }
            .padding(.leading, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            if let url = URL(string: "rupopi://widget/catat?homeWidget") {
                Link(destination: url) {
                    Text(entry.streakLoggedToday ? "+ Catat" : "Catat")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.24))
                        .clipShape(Capsule())
                }
                .padding(.top, 14)
                .padding(.trailing, 14)
            }
        }
    }
}

struct RupopiStreakWidget: Widget {
    let kind: String = "RupopiStreakWidget"

    var body: some WidgetConfiguration {
        let config = StaticConfiguration(kind: kind, provider: RupopiTimelineProvider()) { entry in
            RupopiStreakWidgetView(entry: entry)
        }
        .configurationDisplayName("Streak & Rupi")
        .description("Pantau streak harian bareng Rupi (tersedia 2x2 & 4x2 panjang, tap Rupi untuk interaksi).")
        .supportedFamilies([.systemSmall, .systemMedium])

        if #available(iOSApplicationExtension 17.0, *) {
            return config.contentMarginsDisabled()
        } else {
            return config
        }
    }
}

// MARK: - 2. Saldo & Pintasan Cepat (Medium 4x2, Luminous 08A Aura + Peeking Rupi)

struct RupopiQuickSummaryWidgetView: View {
    let entry: RupopiWidgetEntry

    private var isDark: Bool { entry.isDarkTheme }
    private var primaryFg: Color { isDark ? .white : .rupopiInk }
    private var mutedFg: Color { isDark ? Color(red: 185 / 255, green: 173 / 255, blue: 191 / 255) : .rupopiMuted }
    private var circleBg: Color { isDark ? Color.white.opacity(0.10) : Color.white.opacity(0.86) }
    private var circleBorder: Color { isDark ? Color.white.opacity(0.12) : Color(red: 236 / 255, green: 232 / 255, blue: 228 / 255) }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            // Peeking Vector Rupi Mascot tucked on the right flank above the action dock
            RupiWidgetMascotView(
                status: entry.hideBalance ? "freshStart" : (entry.voucherSavingsText.isEmpty ? "freshStart" : "onFire"),
                poked: !entry.hideBalance && !entry.voucherSavingsText.isEmpty
            )
            .frame(width: 82, height: 72)
            .rotationEffect(.degrees(7))
            .offset(x: 6, y: 34)

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 6) {
                    Circle()
                        .fill(isDark ? Color.rupopiLime : Color(red: 27 / 255, green: 143 / 255, blue: 196 / 255))
                        .frame(width: 7, height: 7)

                    Text("Total Saldo")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(mutedFg)
                    Spacer(minLength: 4)

                    if #available(iOSApplicationExtension 17.0, *) {
                        Button(intent: ToggleWidgetPrivacyIntent()) {
                            Image(systemName: entry.hideBalance ? "eye.slash" : "eye")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(primaryFg)
                                .frame(width: 27, height: 27)
                                .background(circleBg)
                                .overlay(Circle().stroke(circleBorder, lineWidth: 1))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)

                        Button(intent: ToggleWidgetThemeIntent()) {
                            Image(systemName: isDark ? "sun.max.fill" : "moon.fill")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(isDark ? .rupopiLime : .rupopiInk)
                                .frame(width: 27, height: 27)
                                .background(circleBg)
                                .overlay(Circle().stroke(circleBorder, lineWidth: 1))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }

                Text(entry.effectiveBalanceText)
                    .font(.system(size: 24, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(primaryFg)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
                    .padding(.trailing, 76)
                    .padding(.top, 2)

                HStack(spacing: 6) {
                    Text(entry.effectiveExpenseText)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(mutedFg)
                        .lineLimit(1)

                    HStack(spacing: 3) {
                        Image(systemName: entry.hideBalance ? "lock.fill" : (entry.voucherSavingsText.isEmpty ? "checkmark.shield.fill" : "sparkles"))
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(isDark ? .rupopiLime : Color(red: 138 / 255, green: 90 / 255, blue: 0 / 255))
                        Text(entry.effectiveHeroBadgeText)
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundColor(isDark ? .rupopiLime : .rupopiInk)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(isDark ? Color(red: 59 / 255, green: 47 / 255, blue: 28 / 255) : Color.rupopiLimeSoft)
                    .clipShape(Capsule())
                }
                .padding(.trailing, 74)
                .padding(.top, 4)

                Spacer(minLength: 8)

                HStack(spacing: 6) {
                    actionTile(
                        label: "Catat",
                        symbol: "square.and.pencil",
                        badgeBg: isDark ? Color.rupopiInk.opacity(0.14) : Color.white.opacity(0.16),
                        badgeFg: isDark ? .rupopiInk : .rupopiLime,
                        route: "catat",
                        bg: isDark ? .rupopiLime : .rupopiInk,
                        fg: isDark ? .rupopiInk : .white
                    )
                    actionTile(
                        label: "Scan",
                        symbol: "doc.viewfinder",
                        badgeBg: Color(red: 216 / 255, green: 106 / 255, blue: 66 / 255).opacity(0.18),
                        badgeFg: Color(red: 216 / 255, green: 106 / 255, blue: 66 / 255),
                        route: "scan",
                        bg: isDark ? Color(red: 44 / 255, green: 36 / 255, blue: 50 / 255) : Color.white.opacity(0.92),
                        fg: primaryFg
                    )
                    actionTile(
                        label: "Suara",
                        symbol: "mic.fill",
                        badgeBg: isDark ? .rupopiLime : .rupopiInk,
                        badgeFg: isDark ? .rupopiInk : .rupopiLime,
                        route: "suara",
                        bg: isDark ? Color(red: 59 / 255, green: 47 / 255, blue: 28 / 255) : .rupopiLime,
                        fg: isDark ? .rupopiLime : .rupopiInk
                    )
                    actionTile(
                        label: "Top Up",
                        symbol: "plus.circle.fill",
                        badgeBg: Color(red: 27 / 255, green: 143 / 255, blue: 196 / 255).opacity(0.18),
                        badgeFg: Color(red: 27 / 255, green: 143 / 255, blue: 196 / 255),
                        route: "isi_saldo",
                        bg: isDark ? Color(red: 44 / 255, green: 36 / 255, blue: 50 / 255) : Color.white.opacity(0.92),
                        fg: primaryFg
                    )
                }
            }
            .padding(13)
        }
        .widgetURL(URL(string: "rupopi://widget/home?homeWidget"))
        .rupopiWidgetBackground {
            if isDark {
                LinearGradient(
                    colors: [
                        Color(red: 29 / 255, green: 23 / 255, blue: 33 / 255),
                        Color(red: 34 / 255, green: 27 / 255, blue: 39 / 255),
                        Color(red: 44 / 255, green: 35 / 255, blue: 51 / 255),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                ZStack {
                    Color.white
                    RadialGradient(
                        colors: [Color(red: 197 / 255, green: 236 / 255, blue: 1.0), Color.clear],
                        center: .topTrailing,
                        startRadius: 4,
                        endRadius: 210
                    )
                    RadialGradient(
                        colors: [Color(red: 255 / 255, green: 235 / 255, blue: 194 / 255).opacity(0.65), Color.clear],
                        center: .bottomTrailing,
                        startRadius: 4,
                        endRadius: 170
                    )
                }
            }
        }
    }

    @ViewBuilder
    private func actionTile(
        label: String,
        symbol: String,
        badgeBg: Color,
        badgeFg: Color,
        route: String,
        bg: Color,
        fg: Color
    ) -> some View {
        if let url = URL(string: "rupopi://widget/\(route)?homeWidget") {
            Link(destination: url) {
                VStack(spacing: 3) {
                    Image(systemName: symbol)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(badgeFg)
                        .frame(width: 21, height: 21)
                        .background(badgeBg)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    Text(label)
                        .font(.system(size: 10.5, weight: .heavy))
                        .foregroundColor(fg)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(bg)
                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            }
        }
    }
}

struct RupopiQuickSummaryWidget: Widget {
    let kind: String = "RupopiQuickSummaryWidget"

    var body: some WidgetConfiguration {
        let config = StaticConfiguration(kind: kind, provider: RupopiTimelineProvider()) { entry in
            RupopiQuickSummaryWidgetView(entry: entry)
        }
        .configurationDisplayName("Saldo & Pintasan Cepat")
        .description("Total saldo, toggle privasi & tema gelap/terang, serta pintasan Catat, Scan, Suara, Top Up.")
        .supportedFamilies([.systemMedium])

        if #available(iOSApplicationExtension 17.0, *) {
            return config.contentMarginsDisabled()
        } else {
            return config
        }
    }
}

// MARK: - 3. Target Tabungan, Tagihan & Budget Bento (Medium 4x2)

struct RupopiGoalsBillsWidgetView: View {
    let entry: RupopiWidgetEntry

    private var isDark: Bool { entry.isDarkTheme }
    private var primaryFg: Color { isDark ? .white : .rupopiInk }
    private var mutedFg: Color { isDark ? Color(red: 185 / 255, green: 173 / 255, blue: 191 / 255) : .rupopiMuted }
    private var circleBg: Color { isDark ? Color.white.opacity(0.10) : Color.white.opacity(0.90) }
    private var billBg: Color {
        if entry.billIsUrgent {
            return isDark ? .rupopiCarbonDanger : Color(red: 1.0, green: 241 / 255, blue: 242 / 255)
        }
        return isDark ? Color(red: 23 / 255, green: 34 / 255, blue: 48 / 255) : Color(red: 238 / 255, green: 245 / 255, blue: 1.0)
    }
    private var budgetBg: Color {
        if entry.budgetIsWarning {
            return isDark ? Color(red: 51 / 255, green: 39 / 255, blue: 20 / 255) : Color(red: 1.0, green: 251 / 255, blue: 235 / 255)
        }
        return isDark ? Color(red: 38 / 255, green: 31 / 255, blue: 25 / 255) : Color(red: 1.0, green: 245 / 255, blue: 235 / 255)
    }

    var body: some View {
        let goal = entry.activeGoal
        let titleText = entry.savingsGoals.count > 1
            ? "\(goal.title) (\(min(entry.goalIndex, entry.savingsGoals.count - 1) + 1)/\(entry.savingsGoals.count))"
            : goal.title
        let collectedText = entry.hideBalance ? "Rp ---" : goal.collected
        let targetText = entry.hideBalance ? "\(goal.pct)% tercapai" : goal.target

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 8) {
                // Expressive Goal Icon Badge
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Color(red: 240 / 255, green: 160 / 255, blue: 32 / 255).opacity(isDark ? 0.28 : 0.14))
                    Image(systemName: entry.hasSavingsGoal ? "star.fill" : "sparkles")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(isDark ? .rupopiLime : Color(red: 138 / 255, green: 90 / 255, blue: 0 / 255))
                }
                .frame(width: 34, height: 34)

                if let url = URL(string: "rupopi://widget/tabungan?homeWidget") {
                    Link(destination: url) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(titleText)
                                .font(.system(size: 13.5, weight: .heavy))
                                .foregroundColor(primaryFg)
                                .lineLimit(1)
                            HStack(spacing: 4) {
                                Text(collectedText)
                                    .font(.system(size: 11, weight: .heavy))
                                    .monospacedDigit()
                                    .foregroundColor(isDark ? .rupopiLime : Color(red: 138 / 255, green: 90 / 255, blue: 0 / 255))
                                    .lineLimit(1)
                                Text(targetText)
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundColor(mutedFg)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
                Spacer(minLength: 4)
                Text("\(goal.pct)%")
                    .font(.system(size: 10.5, weight: .black))
                    .foregroundColor(.rupopiInk)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.rupopiLime)
                    .clipShape(Capsule())

                if #available(iOSApplicationExtension 17.0, *) {
                    if entry.savingsGoals.count > 1 {
                        Button(intent: CycleSavingsGoalIntent()) {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundColor(primaryFg)
                                .frame(width: 24, height: 24)
                                .background(circleBg)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }

                    Button(intent: ToggleWidgetThemeIntent()) {
                        Image(systemName: isDark ? "sun.max.fill" : "moon.fill")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(isDark ? .rupopiLime : .rupopiInk)
                            .frame(width: 24, height: 24)
                            .background(circleBg)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
            }

            // Luminous Emerald-to-Lime Gradient Progress Capsule
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(isDark ? Color(red: 58 / 255, green: 48 / 255, blue: 67 / 255) : Color(red: 236 / 255, green: 232 / 255, blue: 228 / 255))
                        .frame(height: 8)
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 240 / 255, green: 160 / 255, blue: 32 / 255),
                                    Color(red: 255 / 255, green: 181 / 255, blue: 46 / 255),
                                    Color.rupopiLime,
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(
                            width: max(12, geo.size.width * CGFloat(goal.pct) / 100.0),
                            height: 8
                        )
                }
            }
            .frame(height: 8)
            .padding(.top, 9)

            Spacer(minLength: 8)

            // Bottom Color-Coded Split Bento Tiles: Tagihan & Budget
            HStack(spacing: 7) {
                if let billUrl = URL(string: "rupopi://widget/tagihan?homeWidget") {
                    Link(destination: billUrl) {
                        HStack(spacing: 7) {
                            Image(systemName: "calendar.badge.clock")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(entry.billIsUrgent ? .rupopiDanger : Color(red: 53 / 255, green: 114 / 255, blue: 198 / 255))
                                .frame(width: 26, height: 26)
                                .background((entry.billIsUrgent ? Color.rupopiDanger : Color(red: 53 / 255, green: 114 / 255, blue: 198 / 255)).opacity(0.14))
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            VStack(alignment: .leading, spacing: 1.5) {
                                Text(entry.billTitle)
                                    .font(.system(size: 11.5, weight: .heavy))
                                    .foregroundColor(primaryFg)
                                    .lineLimit(1)
                                Text(entry.billDueText)
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(entry.billIsUrgent ? (isDark ? Color(red: 252 / 255, green: 165 / 255, blue: 165 / 255) : .rupopiDanger) : mutedFg)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(billBg)
                        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                    }
                }

                if let budgetUrl = URL(string: "rupopi://widget/budget?homeWidget") {
                    Link(destination: budgetUrl) {
                        HStack(spacing: 7) {
                            Image(systemName: "chart.pie.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(entry.budgetIsWarning ? .rupopiWarning : Color(red: 216 / 255, green: 106 / 255, blue: 66 / 255))
                                .frame(width: 26, height: 26)
                                .background((entry.budgetIsWarning ? Color.rupopiWarning : Color(red: 216 / 255, green: 106 / 255, blue: 66 / 255)).opacity(0.15))
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            VStack(alignment: .leading, spacing: 1.5) {
                                Text(entry.budgetTitleText)
                                    .font(.system(size: 11.5, weight: .heavy))
                                    .foregroundColor(primaryFg)
                                    .lineLimit(1)
                                Text(entry.hideBalance && entry.hasBudgets ? "\(entry.budgetUsedPct)% terpakai" : entry.budgetSubtitleText)
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(entry.budgetIsWarning ? (isDark ? Color(red: 252 / 255, green: 211 / 255, blue: 77 / 255) : .rupopiWarning) : mutedFg)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(budgetBg)
                        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                    }
                }
            }
        }
        .padding(12)
        .widgetURL(URL(string: "rupopi://widget/tabungan?homeWidget"))
        .rupopiWidgetBackground {
            if isDark {
                LinearGradient(
                    colors: [
                        Color(red: 42 / 255, green: 33 / 255, blue: 48 / 255),
                        Color(red: 29 / 255, green: 23 / 255, blue: 33 / 255),
                        Color(red: 36 / 255, green: 29 / 255, blue: 34 / 255),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                ZStack {
                    Color.white
                    RadialGradient(
                        colors: [Color(red: 255 / 255, green: 235 / 255, blue: 194 / 255), Color.clear],
                        center: .topLeading,
                        startRadius: 4,
                        endRadius: 210
                    )
                    RadialGradient(
                        colors: [Color(red: 1.0, green: 243 / 255, blue: 209 / 255).opacity(0.75), Color.clear],
                        center: .topTrailing,
                        startRadius: 4,
                        endRadius: 170
                    )
                }
            }
        }
    }
}

struct RupopiGoalsBillsWidget: Widget {
    let kind: String = "RupopiGoalsBillsWidget"

    var body: some WidgetConfiguration {
        let config = StaticConfiguration(kind: kind, provider: RupopiTimelineProvider()) { entry in
            RupopiGoalsBillsWidgetView(entry: entry)
        }
        .configurationDisplayName("Target, Tagihan & Budget")
        .description("Pantau & geser target tabungan, tagihan terdekat, serta budget bulanan langsung dari homescreen.")
        .supportedFamilies([.systemMedium])

        if #available(iOSApplicationExtension 17.0, *) {
            return config.contentMarginsDisabled()
        } else {
            return config
        }
    }
}

// MARK: - WidgetBundle Entrypoint

@main
struct RupopiWidgetBundle: WidgetBundle {
    var body: some Widget {
        RupopiStreakWidget()
        RupopiQuickSummaryWidget()
        RupopiGoalsBillsWidget()
    }
}
