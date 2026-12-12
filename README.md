# Morphe JVM

The patcher of [Morphe Manager](https://github.com/MorpheApp/morphe-manager) runs on the OpenJDK
that [Termux](https://github.com/termux/termux-packages) builds for Android, in a process of its
own. This repository builds that package with the few changes Morphe needs on top, and publishes
the runtimes the app embeds as releases. Termux keeps the latest build of each package alone, so
the app downloads them from here.

## JDK 28 early access

This branch builds the early-access tag `jdk-28+28` instead of 25, as an experiment. Termux has no
recipe for 28, so `prepare.sh` derives `openjdk-28` from its `openjdk-25` recipe, and
`openjdk-28/` holds the patches of Termux rebased onto 28 next to the ones of Morphe. Of the 37
patches of Termux, 0027, 0032 and 0033 are upstream in 28 and left out. 0013 lost its x86 part,
which 28 no longer needs. 0015 moved to `os_posix.cpp`, where `os::jvm_path` now lives, 0023 has
the new places of the temporary and debug directories, and 0034 changes `SetExecutableOrigin` in
`JdkNativeCompilation.gmk`. The boot JDK is the early-access build of the same tag.

## Changes to Termux

`openjdk-25/` holds the changes `prepare.sh` makes to the `openjdk-25` recipe of termux-packages:
diffs of the recipe itself (`*.diff`), and patches of the OpenJDK sources (`*.patch`), named
`morphe-*`, so they apply after the patches of Termux.

- `build.sh.diff`: G1 on 32-bit ARM, which the recipe turns off together with LTO, as both crashed
  there on 24. With LTO off, G1 runs, and on a Redmi 9 it patched TikTok with Hushfeed in 132 s,
  where SerialGC took 194 s.

- `morphe-0001-arm-align-DataLayout-header-to-cells.patch`: on 32-bit ARM, every build made with
  clang loops forever once a flag is set in the profile of a method. The header of `DataLayout` holds
  a `u8`, so clang takes it as 8-byte aligned and turns the 4-byte alignment of the byte CAS on its
  flags into an 8-byte one, while profile cells put it on 4-byte boundaries. The CAS then changes
  the cell before it, and the flag it waits for is never set. GCC builds are not affected. Reported
  to Termux as [termux-packages#33790](https://github.com/termux/termux-packages/issues/33790), and
  no longer needed once the recipe fixes it.

- `morphe-0002-cds-sort-metadata-objects-without-qsort.patch`: a JVM that records for an AOT cache
  writes what it recorded as it exits, and sorts the metadata objects for that with `qsort()`, so
  the ones with embedded pointers come last. The `qsort()` of Android up to 16 switches to an
  insertion sort once a pass swaps nothing, which takes quadratic time on such a list, and the JVM
  kept a core busy for minutes after a run instead of exiting in seconds. The lists are in id order
  already, so the patch partitions them in one pass.

- `morphe-0003-hotspot-bionic-functions-are-not-noexcept.patch`: HotSpot 28 forbids some C library
  functions by declaring them again, `noexcept` on Linux to match glibc. Bionic declares them
  without it, and clang rejects the mismatch, so the patch leaves `noexcept` off on Android.

- `morphe-0004-arm-pass-math-intrinsic-doubles-in-core-registers-with-softfp.patch`: on 32-bit
  ARM, the interpreter answered `Math.pow`, `abs`, `sqrt`, `exp`, `log`, `log10`, `sin`, `cos` and
  `tan` with garbage until the caller was compiled: `Math.pow(2.0, 10.0)` was 1.0, and
  `String.format("%.2f", 3.14159)` was `0.00`. Android builds for the softfp ABI, which passes
  doubles to C functions in core registers, and the entries of these methods took it for the
  hard-float one. The patch passes and returns them in core registers whenever the ABI is not
  hard-float. Unchanged in 28, and on main as morphe-0003.

- `morphe-0005-arm-declare-fp_args-of-java_return_convention-for-softfp.patch`: 28 declares a
  counter of `SharedRuntime::java_return_convention` for hard-float only but uses it for every ABI,
  so the softfp build for 32-bit ARM did not compile.

Everything else is the recipe of Termux as it is.

## The runtime

`bundle.sh` lays out one runtime per architecture from the packages the build made, as
`openjdk-<arch>.tar.xz`: the JDK without what only a JDK installed in Termux uses (demos, headers,
man pages, the certificates link), with the libraries of Termux it links against in `lib/` under
their sonames (`libandroid-spawn.so`, `libc++_shared.so`, `libz.so.1`) and their notices in
`legal/<package>/`. The app links the modules it needs from `jmods/` and takes the native files it
needs, see `embeddedJvms` in its `app/build.gradle.kts`.

## Releasing

Run the **Release** workflow with a new tag, such as `jdk-25.0.5.1-1`, the version of the recipe
and a revision of this repository:

- `termux-packages`: the branch, tag or commit of termux-packages whose recipe and scripts build
  the runtime, `master` by default
- `prerelease`: on by default. Once the runtime passes the tests on devices, the same release is
  marked as a full one, so the app keeps the files it was tested with

Every runtime is published for aarch64, arm and x86_64, next to the recipe it was built from with
the patches of this repository (`openjdk-recipe.tar.xz`) and the OpenJDK sources the recipe fetches
(`openjdk-source.tar.gz`), as the GPL requires, and `SHA256SUMS`. The release notes record the
commits and the builder image. The app pins each runtime by its SHA-256.

A release is never changed once the app pins it: a new build goes to a new tag.

## When to release

Only when the app needs it, as every release has to be tested on each ABI and on the oldest and
newest Android the app supports:

- a new update release of OpenJDK 25 with a fix that matters to patching
- a fix of Termux for Android that the JVM needs
- a new patch of this repository

## License

The patches change OpenJDK and are under its license, the GPL-2.0 with the Classpath Exception.
The scripts and workflows are under the MIT License, see `LICENSE.md`.
