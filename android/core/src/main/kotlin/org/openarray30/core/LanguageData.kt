package org.openarray30.core

/** 輸入法所需的全部對照表。[read] 依檔名傳回檔案內容。 */
class LanguageData(read: (String) -> ByteArray) {
    val array = CinTable(read("array30.cin"))
    val arrayShortCode = CinTable(read("array-shortcode.cin"))
    val arrayPhrase = CinTable(read("array-phrase.cin"))
    val zhuyinPhrases = PhraseDictionary(read("zhuyin-phrases.tsv"))
    val associatedPhrases = CinTable(read("associated-phrases.cin"))
    val roots = ArrayRoots(array, arrayShortCode, CinTable(read("array-special.cin")))
}
