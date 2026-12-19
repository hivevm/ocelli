#!/usr/bin/env bash
#
# Check: every GitHub Action is referenced by its full commit SHA.
#
# Verifies: SEC-actions-pinned-to-sha — the action references sensor, run as the check of that
# decision, fails on any other form of a reference. The check runner finds this script by its
# name (NUC-host-is-an-adapter §3). Its self-test, test-check-action-refs.sh, holds that it requires
# the SHA; the sensor's own, test-sensor-action-refs.sh, holds what '--require sha' fails on.
#
# Usage:
#     scripts/host/github/check-action-refs.sh [--root <dir>]
# Exit code 0 when every reference is a full commit SHA, 1 otherwise, 2 on an argument it does not
# read or a root that is no directory.

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=../../lib/bash.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/bash.sh"
# shellcheck source-path=SCRIPTDIR source=../../lib/root.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/root.sh"
usage="scripts/host/github/check-action-refs.sh [--root <dir>]"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
enter_root "${BASH_SOURCE[0]}" "$usage" "$@"
rest_args "${BASH_SOURCE[0]}" "$usage" 0 "${ARGS[@]}"

exec bash "$HERE/sensor-action-refs.sh" --root "$ROOT" --require sha
