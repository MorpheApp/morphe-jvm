# Morphe JVM

The OpenJDK that [Morphe Manager](https://github.com/MorpheApp/morphe-manager) runs its patcher on:
the `openjdk-25` package of [Termux](https://github.com/termux/termux-packages) with a few changes,
published as releases, since Termux keeps only the latest build of a package.

## Changes to Termux

`prepare.sh` applies `openjdk-25/` to the recipe: `*.diff` change the recipe itself, `morphe-*.patch`
the OpenJDK sources, after the patches of Termux.

| Change | ABI | Why |
| --- | --- | --- |
| `build.sh.diff` | arm | Turns G1 back on. The recipe disables it together with LTO, but it runs with LTO off, and patched TikTok on a Redmi 9 in 132 s instead of 194 s with SerialGC. Also leaves out the frame pointers of the VM, which it never reads in Thumb code: C2 compiles 5% faster on a Cortex-A53. |
| `morphe-0002` | all | The `qsort()` of Android up to 16 takes quadratic time on the lists an AOT recording sorts, so the JVM kept a core busy for minutes instead of exiting. The patch sorts them in one pass. |
| `morphe-0003` | arm | The interpreter returned garbage from `Math.pow`, `abs`, `sqrt` and others, and `0.00` for `%.2f`, as it took the softfp ABI of Android for the hard-float one. |
| `morphe-0004` | all | Clang turns a thread-local variable into a slow function call in builds for Android 9 and older, and the VM asks for the current thread all the time. The patch keeps it in the thread slot Android leaves to apps since version 10: C2 compiles 7% faster on a Cortex-A53. Nothing else in the process may use the slot. |
| `morphe-0005` | arm | Hashes with the SHA-1 instructions of ARMv8, which the 32-bit port did not use: 350 MB/s instead of 38 on a Cortex-A53. Every DEX file has a SHA-1 of its content. |

Each patch explains its cause in full. `morphe-0001`, for a hang of every clang build on 32-bit ARM,
is now part of Termux ([#33790](https://github.com/termux/termux-packages/issues/33790)), so building
needs a termux-packages commit from 66f90f65e4 on.

## Releasing

Release only when the app needs it: an OpenJDK update or a Termux fix that matters to patching, or a
new patch here. Every release has to be tested on each ABI and on the oldest and newest Android the
app supports.

1. Run the **Release** workflow with a new tag, the version of the recipe and a revision of this
   repository, such as `jdk-25.0.5.1-1`. `termux-packages` picks the commit to build from.
2. Test the pre-release on devices, then mark that same release as a full one, without rebuilding.
3. Pin its tag and SHA-256 sums in `app/build.gradle.kts` of the app. A pinned release never changes.

A release holds `openjdk-<arch>.tar.xz` for aarch64, arm and x86_64 (the JDK and the Termux libraries
it links against, laid out by `bundle.sh`), the recipe and the OpenJDK sources they were built from,
as the GPL requires, and `SHA256SUMS`.

## License

The patches are under the license of OpenJDK, the GPL-2.0 with the Classpath Exception. The scripts
and workflows are under the MIT License, see `LICENSE.md`.
