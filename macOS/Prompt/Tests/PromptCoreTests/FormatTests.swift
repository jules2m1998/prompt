import Foundation
import Testing
@testable import PromptCore

func fixture(_ name: String) throws -> String {
    let url = try #require(Bundle.module.url(forResource: "Fixtures/" + name, withExtension: nil))
    return try String(contentsOf: url, encoding: .utf8)
}

// Port of tests/format.cjs.
@Suite struct FormatTests {
    @Test func exampleRoundTrip() throws {
        let sample = try fixture("entretien.prompt.md")
        #expect(NotesFormat.format(try NotesFormat.parse(sample)) == sample)
    }

    @Test func bomAndWindowsLineEndings() throws {
        let sample = try fixture("entretien.prompt.md")
        let windows = "\u{FEFF}" + sample.replacingOccurrences(of: "\n", with: "\r\n")
        #expect(NotesFormat.format(try NotesFormat.parse(windows)) == sample)
        let mac = sample.replacingOccurrences(of: "\n", with: "\r")
        #expect(NotesFormat.format(try NotesFormat.parse(mac)) == sample)
    }

    @Test func onlyTheBodyDefinesTheWords() throws {
        let doc = try NotesFormat.parse("# T\n## Test\n? Essai ?\n? Encore ?\n= Aperçu\n\nMon texte.\n\nMa suite.")
        let item = doc.sections[0]
        #expect(item.questions.count == 2)
        #expect(item.preview == "Aperçu")
        #expect(item.words.joined(separator: " ") == "Mon texte. Ma suite.")
        #expect(item.body == "Mon texte.\n\nMa suite.")
    }

    @Test func generatedIdentifierWithoutCollision() throws {
        let doc = try NotesFormat.parse("# T\n## A\nx\n## B {#section-1}\ny")
        #expect(doc.sections[0].id != doc.sections[1].id)
        #expect(doc.sections[1].id == "section-1")
        #expect(doc.sections[0].id == "section-1-bis")
        let out = NotesFormat.format(doc)
        #expect(NotesFormat.format(try NotesFormat.parse(out)) == out)
    }

    @Test(arguments: [
        "## Une section\ntexte",
        "# Mon texte",
        "# T\n## A\n? Question ?",
        "# T\n# B\n## A\ntexte",
        "# T\n## A\n= X\n= Y\ntexte",
        "# T\n## A\ntexte\n? X",
        "# T\n## A\n? \ntexte",
        "# T\n## A {#id}\nx\n## B {#id}\ny",
        "# T\n## A {#0}\nx",
        "# T\n## Début\n[[jeu:Souris]]",
        "",
    ])
    func rejects(text: String) {
        #expect(throws: FormatError.self) { try NotesFormat.parse(text) }
    }

    @Test func duplicateIdentifierReportsTheLine() {
        do {
            _ = try NotesFormat.parse("# T\n## A {#id}\nx\n## B {#id}\ny")
            Issue.record("The document should have been rejected")
        } catch let error as FormatError {
            #expect(error.line == 4)
            #expect(error.localizedDescription.contains("Line 4"))
        } catch { Issue.record("Erreur inattendue") }
    }

    @Test func stylesDoNotAffectWords() throws {
        let doc = try NotesFormat.parse("# T\n## Début\n**En _deux_ mots**, <u>merci</u>.")
        let item = doc.sections[0]
        #expect(item.body == "En deux mots, merci.")
        #expect(item.styles[3].rawValue == 3)
        #expect(item.styles[14].rawValue == 4)
        #expect(try NotesFormat.parse(NotesFormat.format(doc)).sections[0].styles == item.styles)
    }

    @Test func reservedCharactersStayLiteral() throws {
        var doc = try NotesFormat.parse("# T\n## Début\nBonjour")
        let body = "? Question\n= résultat\n# Titre\n## note\n**texte** _mot_ <u> \\ [[pause:1]] 🎤"
        doc.sections[0].body = body
        doc.sections[0].styles = []
        let again = try NotesFormat.parse(NotesFormat.format(doc)).sections[0]
        #expect(again.body == body)
        #expect(again.cues.isEmpty)
    }

    @Test func styleCombinations() throws {
        var doc = try NotesFormat.parse("# T\n## Début\nabcdefgh")
        let styles = (0..<8).map { TextStyle(rawValue: UInt8($0)) }
        doc.sections[0].styles = styles
        #expect(try NotesFormat.parse(NotesFormat.format(doc)).sections[0].styles == styles)
    }

    @Test func cuesAreNotSpokenText() throws {
        let raw = try fixture("repetition.prompter.md")
        let doc = try NotesFormat.parse(raw)
        let entry = doc.sections[0]
        #expect(entry.words.count == 21)
        #expect(entry.cues[0].kind == .note("Regarde la caméra"))
        #expect(entry.cues[1].kind == .pause(1))
        let cinq = (entry.body as NSString).range(of: "cinq").location
        #expect(entry.styles[cinq] == .accent)
        #expect(NotesFormat.format(doc) == raw)
    }

    @Test func plainText() throws {
        let doc = try #require(NotesFormat.documentFromPlainText("# Pas un titre\n? ni une question\n\nSuite."))
        let again = try NotesFormat.parse(NotesFormat.format(doc))
        #expect(again.sections[0].body == "# Pas un titre\n? ni une question\n\nSuite.")
        #expect(NotesFormat.documentFromPlainText("  \n ") == nil)
    }

    @Test func effectivePreview() throws {
        let doc = try NotesFormat.parse(try fixture("entretien.prompt.md"))
        #expect(doc.sections[1].effectivePreview == "Refonte mobile avec trois développeurs")
        #expect(doc.sections[0].effectivePreview.hasSuffix("…"))
        #expect(doc.sections[0].effectivePreview.count <= 73)
    }
}
