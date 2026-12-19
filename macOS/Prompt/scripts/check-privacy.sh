#!/bin/bash
# Checks the promise "local only" against the source code.
# Fails if the application gains network code, a remote model, an
# undocumented system call, or a place where speech could be written to disk.
# Usage: scripts/check-privacy.sh
set -uo pipefail
cd "$(dirname "$0")/.."
status=0

check() {
  local label="$1" pattern="$2"
  local hits
  hits="$(grep -rnE "$pattern" Sources --include='*.swift' || true)"
  if [[ -n "$hits" ]]; then
    echo "FAIL  $label"
    echo "$hits" | sed 's/^/      /'
    status=1
  else
    echo "ok    $label"
  fi
}

check "no network API"            'URLSession|URLRequest|NWConnection|NWListener|CFSocket|import Network|WKWebView|WebView'
check "no remote address"         '"(https?|wss?|ftp)://'
check "no remote language model"  'PrivateCloudCompute|OpenAI|api[_-]?key|Bearer '
check "no analytics"              'Analytics|Telemetry|Crashlytics|Sentry'
check "no private system call"    'CGSSetConnectionProperty|_CGS|dlsym\(|NSClassFromString\("_'
check "no screen capture"         'SCStream|SCShareableContent|CGWindowListCreateImage|CGDisplayStream'
check "no audio written to disk"  'AVAudioFile|AVAudioRecorder|AVAssetWriter'

# Transcripts and conversation turns live in memory only: the types that
# hold them must not be Codable, so they cannot be saved by accident.
for type in TranscriptSegment ConversationTurn; do
  if grep -rnE "struct $type[^{]*Codable" Sources --include='*.swift' >/dev/null; then
    echo "FAIL  $type must not be Codable"; status=1
  else
    echo "ok    $type stays in memory (not Codable)"
  fi
done

exit $status
