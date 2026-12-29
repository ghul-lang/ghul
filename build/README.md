# Build scripts
Scripts required for local and CI builds. Most of these scripts are internal to the build process, but `bootstrap.sh`, `compare-output.sh` and `coverage.sh` can be run directly.

## `bootstrap.sh`
Bootstraps the compiler by compiling it with itself, then checks that the result reproduces itself: it runs three pack-and-install passes and compares the assemblies passes 2 and 3 produced byte for byte, which must be identical. Where those differ it runs a fourth pass and compares that with pass 3 instead, since a source change that fixes the compiler's own emission reaches the fixed point a pass later. That is a fair comparison only because emission is deterministic — the module version id is a hash of the content and the PE stamp comes from the same hash, so nothing carries the clock, and every pass stamps the same assembly version. Must be run with the working directory set to the root of the repo.

## Checks to run before a runtime release
No CI run includes the four below. Run them by hand, before a release of ghul-runtime or after a change to what the compiler writes into a library, to the optimized native target or to its warnings.

### `rebuilt-runtime-tests.sh`
Builds ghul-runtime from a checkout with a published compiler, and runs the .NET and cross-assembly tests with it. CI tests a compiler with a released runtime, which an older compiler built, so a fault in what a compiler writes into a library would otherwise first show in the next runtime release. `runtime-package.sh` builds the package.

```sh
build/rebuilt-runtime-tests.sh ../ghul-runtime 97.22.7
```

### `random-programs.sh`
Builds random programs from `tools/inference-fuzz` for native, unoptimized and optimized, and checks that both print the same. Its arguments are the first seed, how many programs, and a directory for the ones that differ: each gets a subdirectory named after its seed, holding the program and both outputs. Use seeds that no one has tested yet, since a seed always gives the same program.

It needs the native compiler in `hosts/llvm/ghul`, ghul-runtime's source in `libraries/ghul-runtime`, and ghul-llvm and ghul-test:

```sh
export PATH="$(dirname "$(build/ghul-llvm.sh ~/.cache/ghul-llvm-bin)"):$PATH"
export GHUL_TEST="$(build/fetch-ghul-test.sh)"
build/random-programs.sh 1 400 different-programs
build/random-programs.sh 77 1 different-programs    # one program again, from the seed a run reported
```

### `compare-diagnostics.sh`
Type-checks every program in the directories it is given with two compilers, and writes a Markdown list of the diagnostics that differ. A difference isn't a failure: read the list. Each compiler is a directory with `ghul-compiler` and the `ghul-runtime.dll` it compiles against, as in the `ghul-compiler` directory of a release's `ghul-compiler-linux-x64.tar.gz`.

```sh
build/compare-diagnostics.sh 97.22.6/ghul-compiler 97.22.7/ghul-compiler report.md ../ghul-rosetta-code/tasks ../ghul-dev/examples
```

### `cell-program-check.sh`
Compiles programs from `integration-tests/semantic` both alone and as cells with `--cell-program`, and checks that the compiler reports the same warnings and errors. It takes about 3 minutes for a sixth of the tests. It needs a native compiler, and the same libraries and tools as `random-programs.sh`. Run it after a change to how the compiler treats cells.

```sh
build/cell-program-check.sh hosts/llvm/ghul
build/cell-program-check.sh hosts/llvm/ghul my-program    # programs of your own
```

## `compare-output.sh`
Checks that a change leaves the compiler's output byte-identical. It publishes the compiler from the working tree and from a base commit (`origin/main` unless `--base` names another), compiles a set of integration tests with each, in release and with `--debug`, and compiles the compiler's own source with each. Every assembly and PDB is compared byte for byte, along with whether each compilation succeeded. It prints `identical`, or each difference followed by where the outputs were kept.

```sh
build/compare-output.sh                      # il tests and the smoke set
build/compare-output.sh --all                # il and execution tests, several times longer
build/compare-output.sh semantic/some-test   # chosen directories under integration-tests/
```

Use it for any change meant to leave output unchanged, such as a refactor of the IR or the CIL backend. It needs a clean enough checkout for `git worktree add` to work, and must be run from the root of the repo.

## `coverage.sh`
Measures how much of the compiler's own ghūl source each test suite executes: unit, integration, cross-assembly, and analysis.

The compiler is built with debug information so that a Portable PDB maps the emitted IL back to `.ghul` source. Coverlet instruments the built compiler assembly itself for every suite. The unit tests call into the copy beside their own program, which is instrumented and then run. The other three suites spawn the compiler as a separate process, and every spawned process — including MSBuild's, for cross-assembly — runs the instrumented copy. This script only captures — each suite's Cobertura report lands in `coverage/` and the script stops there.

```sh
build/coverage.sh                                   # integration tests only
build/coverage.sh --suite all                       # every suite
build/coverage.sh --filter integration-tests/parse  # one subdirectory
```

Turning the captured reports into the HTML report is [ghul-lang/ghul-coverage-report](https://github.com/ghul-lang/ghul-coverage-report)'s job, not this script's: its own scheduled workflow checks out this repo, runs this script, and builds+deploys the report to [GitHub Pages](https://ghul-lang.github.io/ghul-coverage-report/) — `coverage-data-tool` builds the namespace/type/method breakdown and drives the compiler's own analyser for syntax highlighting and hover info, and `site/` (a VitePress project) renders that into the report.

Instrumentation slows the integration suite by roughly an order of magnitude, so coverage capture is a periodic job rather than part of the pull-request gate. Debug information is turned on per invocation through MSBuild properties, so ordinary builds and the released package are unaffected.

`--help` documents the remaining options.
