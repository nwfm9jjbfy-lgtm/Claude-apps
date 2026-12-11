#!/usr/bin/env python3
"""把 RIME 的 wubi86.dict.yaml 转换成键盘使用的五笔码表。

来源：https://github.com/rime/rime-wubi （LGPL-3.0，码表源自极点五笔）
用法：
  curl -L -o wubi86.dict.yaml https://raw.githubusercontent.com/rime/rime-wubi/master/wubi86.dict.yaml
  python3 Tools/build_wubi.py wubi86.dict.yaml Keyboard/Resources/wubi86.txt

输出每行：编码<TAB>词<TAB>权重(整数)，按编码排序
"""
import sys


def main(src, dst):
    rows = {}
    body = False
    for line in open(src, encoding="utf-8"):
        line = line.rstrip("\n")
        if line == "...":
            body = True
            continue
        if not body or not line or line.startswith("#"):
            continue
        parts = line.split("\t")
        if len(parts) < 2:
            continue
        word, code = parts[0], parts[1]
        weight = int(parts[2]) if len(parts) > 2 and parts[2].isdigit() else 0
        if not code.isalpha() or code.startswith("z") or len(code) > 4:
            continue
        if len(word) > 8 or not all("\u4e00" <= ch <= "\u9fff" or ch == "〇" for ch in word):
            continue  # 只保留基本汉字，去掉扩展区生僻字和符号
        key = (code, word)
        rows[key] = max(rows.get(key, 0), weight)
    items = sorted(rows.items(), key=lambda kv: (kv[0][0], -kv[1]))
    with open(dst, "w", encoding="utf-8") as out:
        for (code, word), weight in items:
            out.write(f"{code}\t{word}\t{weight // 1000}\n")
    print(f"写入 {len(items)} 条 → {dst}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
