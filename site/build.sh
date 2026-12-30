#!/usr/bin/env bash
# Builds the documentation site into out/ (a static site: any file server can host it).
#
#   site/build.sh            debug build of the generator, then out/
#   site/build.sh --release  optimized generator (minified pages and stylesheet); with djinnc 0.9.0 it does not link
#                            (-O1/-O2 drop std functions the ui library still calls), so CI builds without it
#   site/build.sh --serve    also serves out/ on http://127.0.0.1:3000 while you write
#
# Needs djinnc on the PATH (https://github.com/IDjinn/djinn/releases) with the ui library installed
# (install.sh --ui). Run it from anywhere: it works from the repository root.
set -euo pipefail
cd "$(dirname "$0")/.."

release=""
serve=""
for arg in "$@"; do
  case "$arg" in
    --release) release="-O2" ;;
    --serve) serve="1" ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

# The API reference is generated from the documentation comments of the standard library's sources: DJINN_STD points at
# a std/ folder, otherwise it is fetched from the compiler's repository (DJINN_STD_REF, default master).
api="site/build/api"
if [ -n "${DJINN_STD:-}" ]; then
  rm -rf "$api"
  mkdir -p "$api"
  cp -r "$DJINN_STD"/. "$api"
else
  rm -rf site/build/djinn
  git clone --quiet --depth 1 --filter=blob:none --sparse --branch "${DJINN_STD_REF:-master}" \
    https://github.com/IDjinn/djinn site/build/djinn
  git -C site/build/djinn sparse-checkout set std
  api="site/build/djinn/std"
fi

djinnc site -o site/build/docs-site $release
djinnc site -o site/build/public/app --target web
rm -rf out
site/build/docs-site --out out --public site/build/public --api "$api"
cp site/build/public/*.js out/
if [ -d site/public ]; then cp -r site/public/. out/; fi
site/build/docs-site --page /404 --public out --api "$api" > out/404.html

if [ -n "$serve" ]; then
  exec site/build/docs-site --serve "${PORT:-3000}" --public out --api "$api"
fi
