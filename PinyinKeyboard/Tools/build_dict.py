#!/usr/bin/env python3
"""把 Android 拼音输入法的原始词库转换成键盘扩展使用的词库文件。

来源：AOSP PinyinIME，jni/data/rawdict_utf16_65105_freq.txt（Apache License 2.0）
下载：
  curl -L "https://android.googlesource.com/platform/packages/inputmethods/PinyinIME/+/refs/heads/main/jni/data/rawdict_utf16_65105_freq.txt?format=TEXT" | base64 -d > rawdict.txt
用法：
  python3 Tools/build_dict.py rawdict.txt Keyboard/Resources/pinyin_dict.txt

输出每行：词<TAB>词频(整数)<TAB>拼音（空格分隔，ü 写作 v）
"""
import sys

# 这些音节是叹词（嗯、呒、哼），单独作为完整音节会干扰拼音切分，去掉
SKIP_SYLLABLES = {"m", "n", "ng", "hm", "hng"}
# 原词库把不在 GB2312 里的字标为 1（多数是繁体），这里只保留少量常用的
EXTRA_FLAGGED = {"囧"}


def main(src, dst):
    raw = open(src, "rb").read()
    text = raw.decode("utf-16") if raw[:2] in (b"\xff\xfe", b"\xfe\xff") else raw.decode("utf-8")
    best = {}
    for line in text.splitlines():
        parts = line.split()
        if len(parts) < 4:
            continue
        word, freq, flag, syllables = parts[0], float(parts[1]), parts[2], parts[3:]
        if flag != "0" and word not in EXTRA_FLAGGED:
            continue
        if any(s in SKIP_SYLLABLES for s in syllables):
            continue
        if len(syllables) != len(word):
            continue
        key = (word, " ".join(syllables))
        best[key] = max(best.get(key, 0.0), freq)
    rows = sorted(best.items(), key=lambda kv: (-kv[1], kv[0][1]))
    with open(dst, "w", encoding="utf-8") as out:
        for (word, py), freq in rows:
            out.write(f"{word}\t{max(1, round(freq * 10))}\t{py}\n")
    print(f"写入 {len(rows)} 条 → {dst}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
