import Foundation

/// What voice following needs to know about a spoken language: the sounds
/// of hesitation to drop, the words too common to prove a position, and the
/// numbers a transcript may write as digits where the notes spell them out.
///
/// Words are given in comparison form: lower case, no accents.
public struct AlignmentLanguage: Sendable, Equatable {
    public var code: String
    /// Hesitations. Removed from both the notes and what is heard.
    public var fillers: Set<String>
    /// Function words. They may be matched, but never count as evidence.
    public var common: Set<String>
    /// Number words to digits, so that “five” and “5” compare equal.
    public var numbers: [String: String]

    public init(code: String, fillers: Set<String>, common: Set<String>, numbers: [String: String]) {
        self.code = code
        self.fillers = fillers
        self.common = common
        self.numbers = numbers
    }

    private static func words(_ text: String) -> Set<String> {
        Set(text.split(separator: " ").map(String.init))
    }

    /// `names` lists zero to twenty, then thirty to ninety by tens, then
    /// hundred and thousand. An underscore skips a word that is too
    /// ambiguous to convert (an article, for instance).
    private static func numbers(_ names: String) -> [String: String] {
        let values = Array(0...20) + [30, 40, 50, 60, 70, 80, 90, 100, 1000]
        var map: [String: String] = [:]
        for (name, value) in zip(names.split(separator: " "), values) where name != "_" {
            for variant in name.split(separator: "/") { map[String(variant)] = String(value) }
        }
        return map
    }

    public static let french = AlignmentLanguage(
        code: "fr",
        fillers: words("euh hum bon bah ben hein"),
        common: words("je j un une le la les de des du dans que qui qu et ou au aux a sur par nous vous mon ma mes il elle ils elles on pas ne pour avec ce ca cette ces est suis ont sont depuis notre votre ai mais donc alors aussi comme se son sa ses tu en y l d c n s m t"),
        numbers: numbers("zero _ deux trois quatre cinq six sept huit neuf dix onze douze treize quatorze quinze seize _ _ _ vingt trente quarante cinquante soixante _ _ _ cent mille"))

    public static let english = AlignmentLanguage(
        code: "en",
        fillers: words("um uh uhm umm er erm hmm mm"),
        common: words("i a an the of to in on at by for with from and or but so if as is am are was were be been being it its this that these those he she we you they me my our your his her their them us do does did have has had not no yes will would can could should there here what which who when where how than then also just very"),
        numbers: numbers("zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty thirty forty fifty sixty seventy eighty ninety hundred thousand"))

    public static let spanish = AlignmentLanguage(
        code: "es",
        fillers: words("eh em este pues mmm"),
        common: words("yo tu el ella nosotros ellos un una unos unas la los las lo de del en que y o a al por para con sin se su sus mi mis es son soy era fue ha han he no si como mas pero muy ya tambien este esta estos estas ese esa eso nos me te le les"),
        numbers: numbers("cero _ dos tres cuatro cinco seis siete ocho nueve diez once doce trece catorce quince dieciseis diecisiete dieciocho diecinueve veinte treinta cuarenta cincuenta sesenta setenta ochenta noventa cien/ciento mil"))

    public static let german = AlignmentLanguage(
        code: "de",
        fillers: words("ah ahm ehm hm tja"),
        common: words("ich du er sie es wir ihr der die das den dem des ein eine einen einem einer und oder aber in im an am auf aus bei mit nach von vom zu zum zur fur ist sind war bin hat haben nicht kein auch als wie so dass wenn man mein dein sein unser sich mich dich uns nur noch schon"),
        numbers: numbers("null _ zwei drei vier funf sechs sieben acht neun zehn elf zwolf dreizehn vierzehn funfzehn sechzehn siebzehn achtzehn neunzehn zwanzig dreissig/dreiig vierzig funfzig sechzig siebzig achtzig neunzig hundert tausend"))

    public static let italian = AlignmentLanguage(
        code: "it",
        fillers: words("ehm eh mmm beh boh"),
        common: words("io tu lui lei noi voi loro un una uno il lo la i gli le di del della dei a al alla da dal in nel nella su con per tra fra e o ma che chi non si mi ti ci vi ne e sono sei ha hanno ho era come anche piu molto questo questa questi quello quella se mio tuo suo nostro"),
        numbers: numbers("zero _ due tre quattro cinque sei sette otto nove dieci undici dodici tredici quattordici quindici sedici diciassette diciotto diciannove venti trenta quaranta cinquanta sessanta settanta ottanta novanta cento mille"))

    public static let portuguese = AlignmentLanguage(
        code: "pt",
        fillers: words("ah eh hum hmm ne tipo"),
        common: words("eu tu ele ela nos voces eles um uma uns umas o a os as de do da dos das em no na nos nas por para com sem que e ou mas se nao sim como mais muito ja tambem este esta isso esse essa meu minha seu sua nosso foi sao sou era tem ha ao aos me te lhe"),
        numbers: numbers("zero _ dois/duas tres quatro cinco seis sete oito nove dez onze doze treze catorze/quatorze quinze dezesseis/dezasseis dezessete/dezassete dezoito dezenove/dezanove vinte trinta quarenta cinquenta sessenta setenta oitenta noventa cem/cento mil"))

    public static let all: [AlignmentLanguage] = [.english, .french, .spanish, .german, .italian, .portuguese]

    /// Used when the spoken language is unknown or has no profile of its own.
    /// Every known function word is treated as common, and only sounds that
    /// are hesitations in every language are dropped. Numbers are left as
    /// they are written: a word can be a number in one language and an
    /// ordinary word in another.
    public static let general = AlignmentLanguage(
        code: "",
        fillers: ["euh", "hum", "um", "uh", "uhm", "umm", "erm", "ehm", "hmm", "mmm"],
        common: all.reduce(into: Set<String>()) { $0.formUnion($1.common) },
        numbers: [:])

    /// Profile for a language code or a locale identifier such as `fr_FR`.
    public static func named(_ identifier: String?) -> AlignmentLanguage {
        guard let identifier else { return .general }
        let code = identifier.lowercased().split(whereSeparator: { $0 == "_" || $0 == "-" }).first.map(String.init) ?? ""
        return all.first { $0.code == code } ?? .general
    }
}
