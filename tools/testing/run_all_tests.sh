#!/usr/bin/env bash
set -eu

if ! flutter_path=$(type -P flutter); then
    printf '%s\n' 'Add the Flutter SDK bin directory to PATH. See tools/testing/README.md.' >&2
    exit 1
fi
if ! command -v setsid >/dev/null; then
    printf '%s\n' 'Install util-linux for setsid, which the runner uses for subprocess cleanup.' >&2
    exit 1
fi

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
flutter_bin=$(dirname -- "$(readlink -f -- "$flutter_path")")
if [[ ! -x "$flutter_bin/dart" ]]; then
    printf '%s\n' 'The Flutter SDK is incomplete. Reinstall Flutter and update PATH.' >&2
    exit 1
fi
exec "$flutter_bin/dart" "$script_dir/test_runner.dart" "$@"
