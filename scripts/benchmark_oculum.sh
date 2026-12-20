#!/usr/bin/env bash
# Never rewrites the real app's manifest. Disposable synthetic harness.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
base=$PWD
home=${OCULUM_TOOLS:-${TMPDIR:-/tmp}}
if [[ -n ${OCULUM_TOOLS:-} ]]; then
  export HOME="$home/home" PUB_CACHE="$home/pub" PATH="$home/flutter/bin:$PATH"
fi
export FLUTTER_SUPPRESS_ANALYTICS=true DART_SUPPRESS_ANALYTICS=true
bench=$(mktemp -d "$home/benchmark.XXXXXX")
printf 'Risultati privati in %s\n' "$bench"
for dir in lib test assets; do ln -s "$base/$dir" "$bench/$dir"; done
sed '/^  assets:/,$d' pubspec.yaml >"$bench/pubspec.yaml"
printf '  assets:\n    - assets/fight/\n' >> "$bench/pubspec.yaml"
cp pubspec.lock "$bench"
cd "$bench"
mkdir web
echo '<!doctype html><html lang="it"><head><meta charset="utf-8"><base href="/"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Oculum</title></head><body style="margin:0;background:#06151a"><script src="flutter_bootstrap.js" async></script></body></html>' >web/index.html
flutter pub get --offline --enforce-lockfile --no-example
suites=(
  encounter_stage eiva eiva_defense fight_preferences element_paint
  element_sound fight_finish fight_sound fight_ink graphics_probe ink_motion fight_light_portrait fight_light_stream fight_editor_preview
)
tests=()
for suite in "${suites[@]}"; do
  tests+=("test/oculum_${suite}_test.dart")
done
flutter test --no-pub -r expanded --concurrency=2 "${tests[@]}"
if [[ ${1:-} == --test-only ]]; then exit; fi
flutter build web --no-pub --no-wasm-dry-run --no-web-resources-cdn --release -O2 --target lib/fight/demo.dart
du -sb build/web
port=${OCULUM_BENCH_PORT:-18769}
python3 -m http.server "$port" --bind 127.0.0.1 --directory build/web >server.log 2>&1 &
server=$!
trap 'kill "$server" 2>/dev/null || true' EXIT
sleep 1
kill -0 "$server"
OCULUM_BENCH_DIR="$bench" node "$base/scripts/benchmark_eiva.cjs" "http://127.0.0.1:$port/" | tee results.jsonl
