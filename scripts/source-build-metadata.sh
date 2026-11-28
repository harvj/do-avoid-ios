#!/bin/sh
set -eu

snapshot() {
    if root=$(git -C "$SRCROOT" rev-parse --show-toplevel 2>/dev/null) &&
        [ "$root" = "$(cd "$SRCROOT" && pwd -P)" ] &&
        commit=$(git -C "$SRCROOT" rev-parse --verify HEAD 2>/dev/null) &&
        changes=$(git -C "$SRCROOT" status --porcelain --untracked-files=normal 2>/dev/null); then
        printf '%s\n' "$commit"
        if [ -n "$changes" ]; then printf 'dirty\n'; else printf 'clean\n'; fi
    else
        printf '\nunavailable\n'
    fi
}

start="$DERIVED_FILE_DIR/doavoid-source-start.txt"
case "$1" in
    begin)
        mkdir -p "$DERIVED_FILE_DIR"
        snapshot > "$start"
        ;;
    finish)
        destination="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH/SourceBuild.txt"
        mkdir -p "$(dirname "$destination")"
        snapshot > "$destination"
        if ! cmp -s "$start" "$destination"; then
            printf '\nchanged\n' > "$destination"
        fi
        ;;
    *) exit 64 ;;
esac
