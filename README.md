# Core-VirtualJaguar

This package integrates the [Virtual Jaguar](https://virtualjaguar.org/)
Atari Jaguar emulator with Provenance. See the
[compatibility matrix](https://virtualjaguar.org/compatibility.html)
for per-game results.

The [original project site](https://icculus.org/virtualjaguar/) documents
earlier standalone releases.

## Updating the core

`Sources/virtualjaguar-libretro` tracks the `provenance` branch of
[Provenance-Emu/virtualjaguar-libretro](https://github.com/Provenance-Emu/virtualjaguar-libretro):
libretro master plus the patches Provenance carries. That fork merges each
libretro master release in automatically (its `sync-upstream` workflow), and
this repo's `Upstream sync` workflow opens a bump PR here when the tip moves.

To bump by hand, from a Provenance checkout:

    Scripts/update-upstream.sh --build

The script moves the submodule, regenerates the `Package.swift` source lists
from upstream's `Makefile.common` (SwiftPM cannot glob), and builds for the
iOS and tvOS Simulator. Then commit here and bump `Cores/VirtualJaguar` in
Provenance. To carry a fix that upstream has not merged yet, cherry-pick it
onto the fork's `provenance` branch. It drops out on its own once upstream
merges it.

## Engine releases

The engine alone (libjaguar, libretro-common and libchdr, with no Provenance
modules) is released as a static `VirtualJaguarEngine.xcframework.zip` for arm64
iOS, tvOS and visionOS (device and simulator), Mac Catalyst and macOS, with its SHA-256 beside it. The
`Release Virtual Jaguar engine` workflow builds it on every pull request that
touches the engine and releases each merge that changes it as the next
`engine-*` patch version. For a minor or major version, run the workflow by
hand on `provenance` with an `engine-MAJOR.MINOR.PATCH` version, or push that
tag. To build it locally:

    Scripts/build_engine.sh

The script sets `PV_VIRTUALJAGUAR_BUILD_ENGINE=1`, which makes `Package.swift`
expose only the engine targets, so it builds outside a Provenance checkout. The
release named `1.0` is the old 2018 `PVVirtualJaguar.framework` build and is
kept as it was.
