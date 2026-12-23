#!/usr/bin/env python3

import sys

# sys.argv[1] にテキストエリアの文字が入ってきます
if len(sys.argv) > 1:
    text = sys.argv[1]
    print(f"Pythonで処理中: {text[::-1]}") # 例: 文字列を反転して返す
