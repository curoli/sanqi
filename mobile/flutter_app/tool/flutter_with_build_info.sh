#!/usr/bin/env bash
set -euo pipefail

xieqi_app_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
xieqi_build_date="$(date -u +'%Y-%m-%dT%H:%M:%SZ')"
xieqi_git_commit="$(git -C "$xieqi_app_dir" rev-parse --verify HEAD)"
if ! git -C "$xieqi_app_dir" diff --quiet HEAD --; then
  xieqi_git_commit="${xieqi_git_commit}-dirty"
fi
cd -- "$xieqi_app_dir"
exec flutter "$@" \
  "--dart-define=XIEQI_BUILD_DATE=$xieqi_build_date" \
  "--dart-define=XIEQI_GIT_COMMIT=$xieqi_git_commit"
