# ghūl compiler

[![CI/CD](https://img.shields.io/github/actions/workflow/status/ghul-lang/ghul/ci.yml?branch=main)](https://github.com/ghul-lang/ghul/actions?query=workflow%3ACI)
[![NuGet version (ghul)](https://img.shields.io/nuget/v/ghul.compiler.svg)](https://www.nuget.org/packages/ghul.compiler/)
[![Release](https://img.shields.io/github/v/release/ghul-lang/ghul?label=release)](https://github.com/ghul-lang/ghul/releases)
[![Release Date](https://img.shields.io/github/release-date/ghul-lang/ghul)](https://github.com/ghul-lang/ghul/releases)
[![Issues](https://img.shields.io/github/issues/ghul-lang/ghul)](https://github.com/ghul-lang/ghul/issues) 
[![License](https://img.shields.io/github/license/ghul-lang/ghul)](https://github.com/ghul-lang/ghul/blob/main/LICENSE)
[![Coverage](https://img.shields.io/endpoint?url=https%3A%2F%2Fghul-lang.github.io%2Fghul-coverage-report%2Fbadge.json)](https://ghul-lang.github.io/ghul-coverage-report/)
[![ghūl](https://img.shields.io/badge/gh%C5%ABl-100%25!-information)](https://ghul.dev)

This is the compiler for the [ghūl programming language](https://ghul.dev). It is a [self-hosting compiler](https://en.wikipedia.org/wiki/Self-hosting_(compilers)): the compiler itself is written entirely in ghūl.

![ghūl logo icon small](https://raw.githubusercontent.com/ghul-lang/ghul-dev/035cc6d3997514d03cbbd7b15133c37bf2a79f4e/src/.vuepress/public/ghul-logo-icon-128.png)

## Targets

The compiler builds native executables, WebAssembly modules and .NET assemblies.

- **Native** builds an executable for Linux on x64 or arm64. It is statically linked by default, with `ghul-llvm`, so it runs on any Linux machine of the same architecture; to link it against the system's glibc and shared libraries instead, set `"link-mode": "dynamic"` in the manifest's `native` section. You build it with the `ghul` command from a `ghul-project.json` manifest.
- **WebAssembly** builds a WasmGC module and a JavaScript loader, which run under Node.js or in a browser that supports WasmGC. You build it with `ghul` from the same manifest, and one project can list both targets.
- **.NET** builds standard .NET 10 assemblies and NuGet packages. You build it with the .NET SDK from a `.ghulproj` project file, and a ghūl program built for .NET can use any .NET library.

The native and WebAssembly targets use ghūl's own library, [ghul-runtime](https://github.com/ghul-lang/ghul-runtime), in place of the .NET libraries. The compiler builds itself with it, and most of the Rosetta Code solutions run on it. See [native executables](https://ghul.dev/native.html) and [WebAssembly](https://ghul.dev/webassembly.html) for what each target compiles, and [the runtime library](https://ghul.dev/runtime-library.html) for what the library declares.

## Prerequisites

On Linux, x64 or arm64, you need only the `ghul` command, installed as [below](#with-the-ghul-command). The first build fetches the compiler and ghūl's libraries, `ghul-llvm` for a native build, and a Node.js to run a WebAssembly program if the machine doesn't have one. On x64, native executables need an x86-64-v3 processor (AVX2 and BMI2, from about 2013 on).

For the .NET target, and for `ghul` on macOS and Windows, you need the [.NET 10 SDK](https://dotnet.microsoft.com/en-us/download/dotnet/10.0). The native target is released for Linux only, so on macOS and Windows you can build for WebAssembly and .NET.

## Getting the compiler

### With the `ghul` command

On Linux, x64 or arm64, one command installs [`ghul`](https://github.com/ghul-lang/ghul-cli) as a native executable:

```sh
curl -fsSL https://raw.githubusercontent.com/ghul-lang/ghul-cli/main/install.sh | sh
ghul new hello
cd hello
ghul run
```

`ghul` installs and updates its own compiler: the first build fetches it into `~/.cache/ghul-cli`, and `ghul update` brings `ghul`, the compiler and the rest of its tools up to their newest releases. On Linux x64 and arm64, `ghul new` makes a project that lists the native target first and WebAssembly second, so `ghul run` builds and runs a native executable, and `ghul run --target wasm` runs the same program under Node.js.

On macOS and Windows, `ghul` doesn't have a native build, so install it as a .NET tool instead: `dotnet tool install -g ghul.cli`.

### For a .NET SDK project

A project built with the .NET SDK uses the compiler as a local .NET tool, [`ghul.compiler`](https://www.nuget.org/packages/ghul.compiler/), pinned in the project's tool manifest, and `dotnet tool restore` fetches it. There are three ways to start one:

- From a [project template](https://www.nuget.org/packages/ghul.templates/): `dotnet new install ghul.templates`, then `dotnet new ghul-console` or `dotnet new ghul-classlib`. A template pins the compiler release it was published with, and `dotnet tool update --local ghul.compiler` brings it up to the newest.
- From the [ghūl repository template](https://github.com/ghul-lang/ghul-repository-template), by creating a new GitHub repository from it.
- In an existing folder, with `dotnet new tool-manifest` and then `dotnet tool install ghul.compiler`.

## Using the compiler

### With the `ghul` command

A `ghul` project is a directory holding a `ghul-project.json` manifest, which names the project, its targets, its sources and the libraries it compiles in. `ghul new hello` writes this one on Linux:

```json
{
    "name": "hello",
    "kind": "program",
    "targets": ["native", "wasm"],
    "sources": ["src/**/*.ghul"],
    "requires": { "compiler": ">=89.3.0" },
    "native": { "requires": { "ghul-llvm": ">=1.14.0" } },
    "dependencies": { "ghul-runtime": { "version": ">=56.2.0" } },
    "test": {
        "sources": ["tests/**/*.ghul"],
        "dependencies": { "ghul-testing": { "git": "https://github.com/ghul-lang/ghul-testing", "version": ">=0.4.2" } }
    }
}
```

It also writes the program as `src/main.ghul`, a first test in `tests/example_tests.ghul`, and a `.gitignore` for the build output in `out/`. From the project directory:

```sh
ghul build          # build into out/native/hello
ghul run            # build, then run; arguments after -- go to the program
ghul test           # build the tests and run every @test() method
ghul build --debug  # build with debug information into out/native-debug/
```

`ghul` builds for the first target in the manifest that the machine can build, and `--target native` or `--target wasm` picks one. `ghul build` leaves an ordinary executable that you can copy to another Linux machine of the same architecture and run there. A WebAssembly build goes into `out/wasm/`. To run it, you need Node.js 22.19 or later on the 22 line, 24.15 or later on the 24 line, or 25 or later, or a browser that supports WasmGC.

`ghul` also runs a single `.ghul` file without a project, as `ghul hello.ghul`, and `ghul repl` starts an interactive session. See [the ghul command](https://ghul.dev/ghul-command.html) for the manifest and the rest of the commands.

### With the .NET SDK

The compiler is driven by MSBuild from a `.ghulproj` project file. See the [ghūl test](https://github.com/ghul-lang/ghul-test) project for a real-world example, or use one of the project templates to get started. By convention ghūl source files have the extension `.ghul`, and the standard MSBuild targets include `**/*.ghul` when building.

Once you have a project file and some ghūl source files, the normal .NET SDK commands build, run, test and pack it:

```sh
dotnet build
dotnet run
dotnet test
dotnet pack
```

A .NET application written in ghūl requires the [.NET 10 runtime](https://dotnet.microsoft.com/download/dotnet/10.0).

## Development environment

### Visual Studio Code

[Visual Studio Code](https://code.visualstudio.com) will give you rich language support via the [ghūl VSCode language extension](https://marketplace.visualstudio.com/items?itemName=degory.ghul).

### Dev container

For a .NET SDK project, any container image with the .NET 10 SDK will do. The one configured here is [`mcr.microsoft.com/devcontainers/dotnet:10.0`](https://mcr.microsoft.com/en-us/artifact/mar/devcontainers/dotnet), Microsoft's dev container build of the SDK, and it runs as that image's non-root `vscode` user. Pin `ghul.compiler` in your project's local .NET tool manifest and the compiler will be restored automatically when the container starts. A minimal worked example is in [this gist](https://gist.github.com/degory/1d6894fe1cf0bf73bb75cbf9c9176a0a).

## Basic ghūl language tutorial

For a short ghūl programming language tutorial and reference, see [GHUL.md](./GHUL.md) in this repository. For more ghūl language details, see the [the ghūl programming language website](https://ghul.dev)

## Gotchas

Like any compiler, the ghūl compiler has [bugs](https://github.com/ghul-lang/ghul/issues?q=is%3Aissue+is%3Aopen+label%3Abug) - issue reports are welcome.

## Building and testing the compiler without .NET

On Linux, x64 or arm64, you can build and test the compiler with its native release, without the .NET SDK. You need only Git, curl and Node.js 24.23 or later; an older Node.js rejects some of the WebAssembly the tests produce:

```sh
git clone https://github.com/ghul-lang/ghul
cd ghul
build/native-gate.sh
```

`build/native-gate.sh` fetches the released native compiler, `ghul-llvm` and `ghul-test`, and clones the newest releases of ghul-runtime and ghul-testing into `libraries/` unless it finds them beside the repository. Then it builds the compiler from this source in two stages, as CI does, installs the result in `hosts/llvm/ghul`, builds the compiler for WebAssembly with it, and runs the test suites that CI runs on llvm and WebAssembly. `--help` lists these suites. `--stage-1` builds one stage, which is enough for a change to tests only. The suites that only run on .NET run in CI.

To build the compiler once without testing it, run these from the repository root:

```sh
build/ghul-link.sh
ghul build
```

`build/ghul-link.sh` fetches the source of [ghul-link](https://github.com/ghul-lang/ghul-link), the linker that is compiled into the compiler, into `libraries/`. `ghul build` builds `ghul-project.json` into `out/native/ghul`.

Visual Studio Code analyses the source from the same manifest with the native compiler, which this repository's settings select. Run `build/ghul-link.sh` before you edit the source there too, or the editor reports `symbol not found: 'Link'`. The dev container runs it for you.

## Contributing

Bug reports, language questions, documentation fixes and code are all welcome. See [CONTRIBUTING.md](./CONTRIBUTING.md) for how to build and test the compiler and how to raise a pull request, and [SECURITY.md](./SECURITY.md) for how to report a suspected vulnerability.
