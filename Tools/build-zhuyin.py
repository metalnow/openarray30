#!/usr/bin/env python3
"""由 OpenVanilla 的 bpmf.cin 與 bpmf-ext.cin 產生 DataTables/zhuyin.cin。

用法：python3 Tools/build-zhuyin.py <OpenVanilla 的 DataTables 目錄>

bpmf.cin 的字序依常用度排列，因此排在前面；bpmf-ext.cin 補上罕用字。
造字區（PUA）及相容漢字會濾掉，因為多半沒有字型，或只是重複的字。
"""
import pathlib
import re
import sys

SLOTS = ["1qaz2wsxedcrfv5tgbyhn", "ujm", "8ik,9ol.0p;/-", "3467"]
SLOT_OF = {key: i for i, keys in enumerate(SLOTS) for key in keys}


def canonical(code):
    slots = [""] * 4
    for key in code:
        if key not in SLOT_OF or slots[SLOT_OF[key]]:
            return None
        slots[SLOT_OF[key]] = key
    return "".join(slots) if any(slots[:3]) else None


def is_wanted(text):
    if len(text) != 1:
        return False
    c = ord(text)
    if 0x3100 <= c <= 0x312F or 0x31A0 <= c <= 0x31BF:
        return False  # 注音符號本身
    return not (0xE000 <= c <= 0xFAFF or c >= 0xF0000 or 0x2F800 <= c <= 0x2FA1F)


def read_table(path):
    inside = False
    for line in path.read_text(encoding="utf-8").splitlines():
        if re.match(r"%chardef\s", line):
            inside = not inside
        elif inside and len(line.split()) == 2:
            yield line.split()


def main():
    source = pathlib.Path(sys.argv[1])
    out = pathlib.Path(__file__).resolve().parent.parent / "DataTables" / "zhuyin.cin"
    table = {}
    for name in ("bpmf.cin", "bpmf-ext.cin"):
        for code, text in read_table(source / name):
            code = canonical(code)
            if code and is_wanted(text):
                table.setdefault(code, {})[text] = None

    header = (source / "bpmf.cin").read_text(encoding="utf-8")
    keynames = re.search(r"%keyname\s+begin\n(.*?)%keyname\s+end", header, re.S).group(1)
    with out.open("w", encoding="utf-8") as f:
        f.write("# 由 Tools/build-zhuyin.py 產生，來源為 OpenVanilla 的 bpmf.cin 與 bpmf-ext.cin\n")
        f.write("%ename Zhuyin\n%cname 注音\n%encoding UTF-8\n%selkey 123456789\n")
        f.write(f"%keyname begin\n{keynames}%keyname end\n%chardef begin\n")
        for code in sorted(table):
            f.writelines(f"{code}\t{text}\n" for text in table[code])
        f.write("%chardef end\n")


main()
