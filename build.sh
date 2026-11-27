#!/usr/bin/env bash
# Build and flash helper for the Nordic Thingy:91 X (nRF Connect SDK v3.4.1).
#
# Run it from an nRF Connect SDK shell, or set NCS_SHELL to a wrapper that
# runs its arguments inside one. Zephyr does not support spaces anywhere in
# the application path, so the script refuses such a path.
#
# Usage:
#   ./build.sh [build]        normal build
#   ./build.sh flash          flash the normal build over USB-C (MCUboot)
#   ./build.sh bench          build with the geofence timing benchmark
#   ./build.sh flash-bench    flash the benchmark build
#   ./build.sh cold           build that deletes the stored GNSS data at every boot
#   ./build.sh flash-cold     flash the cold-start build
#   ./build.sh clean          remove every build directory
#
# The bench and cold builds use their own build directories, so they never
# overwrite the normal build. Environment overrides: BOARD, BUILD_DIR, NCS_SHELL.
set -euo pipefail

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BOARD="${BOARD:-thingy91x/nrf9151/ns}"
BUILD_DIR="${BUILD_DIR:-$APP_DIR/build}"
NCS_SHELL="${NCS_SHELL:-}"
IMAGE="$(basename "$APP_DIR")"   # sysbuild names the application image after its folder

case "$APP_DIR$BUILD_DIR" in
	*" "*) echo "error: the application and build paths must not contain spaces" >&2; exit 1 ;;
esac

run() {
	if [ -n "$NCS_SHELL" ]; then "$NCS_SHELL" "$@"; else "$@"; fi
}

# Build a variant (a Kconfig option turned on) in its own build directory.
build_variant() {
	local name="$1" option="$2"

	run west build -p auto -b "$BOARD" "$APP_DIR" -d "${BUILD_DIR}_${name}" -- \
		"-D${IMAGE}_CONFIG_${option}=y"
	echo "Image: ${BUILD_DIR}_${name}/dfu_application.zip"
}

# Flash the image of a build directory.
flash_dir() {
	local dir="$1"

	[ -f "$dir/dfu_application.zip" ] || {
		echo "error: no image in $dir, build it first" >&2
		exit 1
	}
	run west thingy91x-dfu --chip nrf91 --image "$dir/dfu_application.zip"
}

case "${1:-build}" in
	build)       run west build -p auto -b "$BOARD" "$APP_DIR" -d "$BUILD_DIR"
	             echo "Image: $BUILD_DIR/dfu_application.zip" ;;
	flash)       flash_dir "$BUILD_DIR" ;;
	bench)       build_variant bench DRVF_GEOFENCE_BENCHMARK ;;
	flash-bench) flash_dir "${BUILD_DIR}_bench" ;;
	cold)        build_variant cold DRVF_GNSS_COLD_START ;;
	flash-cold)  flash_dir "${BUILD_DIR}_cold" ;;
	clean)       rm -rf "$BUILD_DIR" "${BUILD_DIR}_bench" "${BUILD_DIR}_cold"
	             echo "Removed the build directories" ;;
	*)           echo "usage: $0 [build|flash|bench|flash-bench|cold|flash-cold|clean]" >&2; exit 2 ;;
esac
