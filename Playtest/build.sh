#!/bin/bash
# Rebuilds the browser playtest from the Swift code in Game/Core.
# Needs Swift 6.0.3 on the PATH and WASM_SDK pointing at the matching
# swiftwasm kit's "wasm32-unknown-wasi" folder.
set -euo pipefail
cd "$(dirname "$0")"
out=build; mkdir -p $out
flags=(); for f in sf_reset sf_advance sf_draw sf_stick sf_hud sf_mode sf_pick sf_match sf_net_start sf_net_step sf_net_receive sf_net_info sf_buffer _initialize; do flags+=(-Xlinker --export=$f); done
swiftc -target wasm32-unknown-wasi -sdk "$WASM_SDK/WASI.sdk" -resource-dir "$WASM_SDK/swift.xctoolchain/usr/lib/swift_static" \
  -static-stdlib -Osize -wmo -parse-as-library -module-name Playtest \
  -Xclang-linker -mexec-model=reactor -Xclang-linker -resource-dir -Xclang-linker "$WASM_SDK/swift.xctoolchain/usr/lib/swift_static/clang" \
  "${flags[@]}" -Xlinker --gc-sections -Xlinker -s ../Game/Core/*.swift Bridge.swift -o $out/game.wasm
{ echo 'const MAPS={'; for m in maps/*.svg; do printf '%s:"%s",\n' "$(basename $m .svg)" "$(base64 -w0 $m)"; done
  printf '};\nconst GAME="%s";\n' "$(gzip -9c $out/game.wasm | base64 -w0)"; } > $out/game.js
cp page.html $out/index.html
# The version for playing a friend: this page plus the small server that connects you.
mkdir -p ../Online/public; cp $out/index.html $out/game.js ../Online/public/
