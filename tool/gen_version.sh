#!/bin/sh
MINOR=$(git rev-list --count --merges HEAD)
LAST=$(git rev-list -1 --merges HEAD)
PATCH=$(git rev-list --count ${LAST:-$(git rev-list --max-parents=0 HEAD)}..HEAD)
BUILD=$(git rev-list --count HEAD)
HASH=$(git rev-parse --short HEAD)
printf "const appVersion = '0.%s.%s+%s';\nconst appHash = '%s';\n" "$MINOR" "$PATCH" "$BUILD" "$HASH" > lib/version.dart
