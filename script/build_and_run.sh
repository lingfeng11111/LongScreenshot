#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-run}"
if [[ "$#" -gt 1 ]]; then
    echo "usage: $0 [run|--debug|--logs|--telemetry|--verify]" >&2
    exit 2
fi

APP_NAME="LongScreenshot"
BUNDLE_ID="com.lingfeng.LongScreenshot"
PROJECT_NAME="LongScreenshot.xcodeproj"
SCHEME="LongScreenshot"
CONFIGURATION="Debug"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_PATH="$ROOT_DIR/$PROJECT_NAME"
DERIVED_DATA_PATH="$ROOT_DIR/.derivedData"
APP_BUNDLE="$DERIVED_DATA_PATH/Build/Products/$CONFIGURATION/$APP_NAME.app"
APP_BINARY="$APP_BUNDLE/Contents/MacOS/$APP_NAME"

if [[ ! -d "$PROJECT_PATH" ]]; then
    echo "Project not found: $PROJECT_PATH" >&2
    exit 1
fi

pkill -x "$APP_NAME" >/dev/null 2>&1 || true

xcodebuild \
    -project "$PROJECT_PATH" \
    -scheme "$SCHEME" \
    -configuration "$CONFIGURATION" \
    -sdk macosx \
    -destination 'platform=macOS' \
    -derivedDataPath "$DERIVED_DATA_PATH" \
    ARCHS='arm64 x86_64' \
    ONLY_ACTIVE_ARCH=NO \
    build

if [[ ! -d "$APP_BUNDLE" || ! -x "$APP_BINARY" ]]; then
    echo "Built application bundle not found: $APP_BUNDLE" >&2
    exit 1
fi

open_app() {
    /usr/bin/open -n "$APP_BUNDLE"
}

verify_process() {
    local attempt
    for attempt in {1..50}; do
        if pgrep -x "$APP_NAME" >/dev/null 2>&1; then
            echo "$APP_NAME is running."
            return 0
        fi
        sleep 0.1
    done

    echo "The app bundle opened, but process $APP_NAME was not observed." >&2
    return 1
}

case "$MODE" in
    run)
        open_app
        ;;
    --debug|debug)
        lldb -- "$APP_BINARY"
        ;;
    --logs|logs)
        open_app
        /usr/bin/log stream --info --style compact --predicate "process == \"$APP_NAME\""
        ;;
    --telemetry|telemetry)
        open_app
        /usr/bin/log stream --info --style compact --predicate "subsystem == \"$BUNDLE_ID\""
        ;;
    --verify|verify)
        open_app
        verify_process
        ;;
    *)
        echo "usage: $0 [run|--debug|--logs|--telemetry|--verify]" >&2
        exit 2
        ;;
esac
