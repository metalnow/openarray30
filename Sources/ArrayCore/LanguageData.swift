import Foundation

/// 輸入法所需的全部對照表。
public final class LanguageData {
    public let array: CinTable
    public let arrayShortCode: CinTable
    public let arrayPhrase: CinTable
    public let zhuyin: CinTable
    public let zhuyinPunctuation: CinTable
    public let zhuyinPhrases: PhraseDictionary
    public let associatedPhrases: CinTable
    public let roots: ArrayRoots

    public init(directory: URL) throws {
        func table(_ name: String) throws -> CinTable {
            try CinTable(contentsOf: directory.appendingPathComponent("\(name).cin"))
        }
        array = try table("array30")
        arrayShortCode = try table("array-shortcode")
        arrayPhrase = try table("array-phrase")
        zhuyin = try table("zhuyin")
        zhuyinPunctuation = try table("zhuyin-punctuation")
        zhuyinPhrases = PhraseDictionary(
            data: try Data(contentsOf: directory.appendingPathComponent("zhuyin-phrases.tsv")))
        associatedPhrases = try table("associated-phrases")
        roots = ArrayRoots(
            main: array, shortCode: arrayShortCode, special: try table("array-special"))
    }
}
