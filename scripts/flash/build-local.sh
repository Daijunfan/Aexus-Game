#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
: "${FLEX_HOME:?Set FLEX_HOME to the extracted Flex 4.6 SDK}"
: "${FFDEC_HOME:?Set FFDEC_HOME to the extracted JPEXS 26.6.0 directory}"
work="$(mktemp -d "${TMPDIR:-/tmp}/temple-flash.XXXXXX")"
trap 'rm -rf "$work"' EXIT
java -Djava.awt.headless=true -Dapplication.home="$FLEX_HOME" -jar "$FLEX_HOME/lib/mxmlc.jar" \
 -load-config="$FLEX_HOME/frameworks/flex-config.xml" -compiler.external-library-path="$FLEX_HOME/frameworks/libs/air/airglobal.swc" \
 -compiler.library-path= -compiler.theme= -static-link-runtime-shared-libraries=true -output="$work/bridge.swf" "$root/scripts/flash/TempleBridge.as"
javac -cp "$FFDEC_HOME/lib/*" -d "$work" "$root/scripts/flash/Adapt.java"
for n in 1 2 3 4; do
  dir="$root/OriginalPlayer/editions/$n"
  java -Djava.awt.headless=true -cp "$work:$FFDEC_HOME/lib/*" Adapt "$dir/original.swf" "$work/bridge.swf" "$dir/local.swf" "$n"
done
