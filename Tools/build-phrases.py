#!/usr/bin/env python3
"""產生 DataTables/zhuyin-phrases.tsv，供注音連續輸入使用。

用法：python3 Tools/build-phrases.py <data.txt>

data.txt 是小麥注音 (https://github.com/openvanilla/McBopomofo) 在 Source/Data 執行
`make data.txt` 的結果。DataTables/zhuyin.cin 裡其餘的罕用字會補在最後。

每行四欄：不含聲調的字碼、完整字碼、詞、分數（-1000 × log10 機率，越小越常用）。
依第一欄的位元組順序排列，程式才能直接用二分搜尋。
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent / "DataTables"
TONES = "3467"
RARE_SCORE = 9000


def is_hanzi(text):
    return all(
        c == "〇" or 0x3400 <= ord(c) <= 0x9FFF or 0x20000 <= ord(c) <= 0x2F7FF
        or 0x30000 <= ord(c) <= 0x3FFFF for c in text)


def main():
    cin = (ROOT / "zhuyin.cin").read_text(encoding="utf-8")
    keynames = re.search(r"%keyname begin\n(.*?)%keyname end", cin, re.S).group(1)
    key_of = {name: key for key, name in (line.split() for line in keynames.splitlines())}

    scores = {}

    def add(code, text, score):
        plain = "".join(k for k in code if k not in TONES)
        entry = (plain, code, text)
        scores[entry] = min(score, scores.get(entry, score))

    for line in open(sys.argv[1], encoding="utf-8"):
        fields = line.split()
        if len(fields) != 3 or line[0] in "#_":
            continue
        reading, text, score = fields
        syllables = reading.split("-")
        if len(syllables) != len(text) or not is_hanzi(text):
            continue
        if all(c in key_of for c in "".join(syllables)):
            add("".join(key_of[c] for c in "".join(syllables)), text, round(-1000 * float(score)))

    for line in cin.split("%chardef begin\n")[1].splitlines():
        if not line.startswith("%"):
            code, text = line.split()
            if (("".join(k for k in code if k not in TONES)), code, text) not in scores:
                add(code, text, RARE_SCORE)

    with (ROOT / "zhuyin-phrases.tsv").open("w", encoding="utf-8") as f:
        f.write("# 由 Tools/build-phrases.py 產生。詞與詞頻來自小麥注音，MIT License，\n")
        f.write("# Copyright (c) 2011-2026 Mengjuei Hsieh et al.\n")
        for (plain, code, text), score in sorted(
            scores.items(), key=lambda item: (item[0][0].encode(), item[1])):
            f.write(f"{plain}\t{code}\t{text}\t{score}\n")


main()
