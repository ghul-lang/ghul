# ghūl: compilation targets

Read this file when you are building for WebAssembly or native executables. It continues sections of [GHUL.md](../GHUL.md), the language reference, under the same headings. GHUL.md is loaded with every session. This file is not.

## compilation targets

GHUL.md describes the `dotnet` and `wasm` targets. The third target, `native`, builds a native executable. `llvm` is another name for it, which `--target` also accepts. A `native` build:

1. type-checks the program against ghul-runtime, as a `wasm` build does
2. writes an LLVM module
3. links the module into an executable with the `ghul-llvm` tool: statically linked by default, or dynamically linked with `--llvm-link-mode dynamic`. The tool must be on the path, or named by `GHUL_LLVM`.

These options control a `native` build:

- `--llvm-output <path>` also keeps the module's text.
- `--llvm-no-link`, with `--llvm-output`, makes the module's text the only output.
- `--llvm-program-only` keeps in that text only the functions compiled from the program's own sources.
- `--debug` adds line tables and variables, so a debugger and a crash's backtrace show ghūl files, lines and variables. It records the full path of each source file on the machine that built the program, because a debugger finds the source with it.
- `--no-line-tables` leaves out the line tables that a build without `--debug` has. The program is smaller, and its backtraces name only the functions.
- `--optimise <0-3>` sets the optimisation level. The default is 2, and 0 for a `--debug` build that doesn't set a level.
- `--llvm-parallel-gc` is accepted and doesn't have any effect: every `native` program links the collector that marks with several threads, as many as there are processors up to four, or `GC_MARKERS` of them if that is set.
- `--llvm-collector default|ghul` is experimental, and chooses the garbage collector. `default` is the collector that `ghul-llvm` links. `ghul` is the one in the core library (see [the collector written in ghūl](#the-collector-written-in-ghūl)).
- `--llvm-link-mode static|dynamic` chooses how the executable is linked. `static`, the default, links it against musl, and the program runs on any Linux of the same architecture. `dynamic` links it against the glibc of the machine it is built on, and lets `--native-library` name the system's shared libraries (see [foreign functions](#foreign-functions)). The program then needs glibc 2.34 or later and those libraries where it runs. Linking dynamically doesn't need a C compiler or development packages.
- `--x86-codegen` uses the compiler's own code generator for the program's machine code, instead of LLVM. The executable runs on x86-64 Linux only, and backtraces and debuggers can't show line numbers for its code. If it can't compile a function, it reports an error that names each such function and the reason. Compile the program without `--x86-codegen` to use LLVM instead. You can only use it to build an executable, so the compiler reports an error if you combine it with `--object`. LLVM still writes the program's data and links it.
- `--x86-no-llvm` does the same as `--x86-codegen`, but the compiler also writes the program's data and links the program, so the build doesn't run `ghul-llvm`. The compiler still reads the C library and the rest of the runtime from the `ghul-llvm` release, so you need the release on the path or named by `GHUL_LLVM`. You can only build a statically linked executable: the compiler reports an error if you combine the option with `--object`, `--library`, `--cells`, `--session` or `--llvm-link-mode dynamic`. You can only combine it with `--cell-link` if you also give `--llvm-collector ghul` (see [cells that the compiler links](sessions.md#cells-that-the-compiler-links)).
- `--x86-object` does the same as `--x86-no-llvm`, but writes an object file instead of linking an executable. The object holds the program's code and data, and refers to the runtime's functions without defining them. It is for a system that has its own runtime and links its own executables. For an object that a C program can link, use [`--object`](#objects).
- `--x86-no-runtime` and `--x86-base <address>` are for a system that has its own runtime, and need `--x86-no-llvm`. With `--x86-no-runtime`, the compiler links the program with only the objects and libraries that you name with `--native-input` and `--native-library`, so you don't need the `ghul-llvm` release. They must define `_start` and every runtime function that the program calls. `--x86-base` gives the address that the program is loaded at, in hexadecimal and a multiple of 4096. The default is `0x200000`.
- `--x86-allow-llvm` is for debugging `--x86-codegen`. It does the same, but leaves the functions it can't compile to LLVM, and lists them in `<output>.x86.log` with the reasons.
- `--x86-alternate` is for debugging `--x86-codegen`. It does the same as `--x86-allow-llvm`, but also leaves every second function to LLVM, to test calls between code from the two.
- `--x86-functions <first>-<last>` is for debugging `--x86-codegen`. It does the same as `--x86-allow-llvm`, but compiles only the functions with those numbers, counting from 1, and leaves the rest to LLVM. `<output>.x86.log` gives the number of functions in the program, and lists the functions in the range by number. If a program goes wrong with `--x86-codegen` and not without it, halve the range until you find the function that causes it.

A library build writes the module's text and doesn't link anything.

For the `native` target, the compiler compiles the whole language except the constructs listed as not yet supported under [what differs on the wasm target](#what-differs-on-the-wasm-target), and the compiler itself is built with it. The compiler reports such a construct as `code generation for <construct> is not supported on the native target`. It reports this only in code that the program reaches. For an executable, the compiler compiles only what the entry point calls, so it doesn't report an unsupported construct elsewhere in a library. A namespace named `llvm` at the root of the program is an error on this target, reported as `a namespace named 'llvm' not supported on the 'native' target`, because LLVM reserves the names that start with `llvm.` for its own intrinsics. A class, struct, trait, union or enum named `llvm` that isn't in a namespace is an error for the same reason, reported as `a type named 'llvm' outside a namespace not supported on the 'native' target`. A namespace or type with that name inside another namespace, such as `Outer.llvm`, is valid.

On the native target, an uncaught exception is reported with the frames it was thrown through, innermost first. The report is the `Unhandled exception.` line, followed by one `   at <name>` line for each frame. The wasm target does the same in a build with `--debug`. In such a build, a throw goes through the loader, so the exception records its stack. Without `--debug`, a throw stays inside the module. This is several times cheaper, but the report doesn't include any frames. A trap that the engine raises, such as an integer division by zero, has its frames in either case.

On the native target, a crash is reported in the same way. The program's output is flushed first. A stack that runs out is reported as `Stack overflow.`. Any other fault (a bus error, an arithmetic fault or an illegal instruction) is reported as `Fatal error.` and the signal. The process then ends with the signal.

A frame has the name that the linker gives the function. On the native target, it also has the file and line, unless you build with `--no-line-tables` or `--x86-codegen`. With line tables, a function inlined into another function has its own frame too. A file in your program is named relative to the directory you run the compiler in, and a file in a library is named by the library and its path in it, such as `ghul-runtime/ghul-core/src/map.ghul`. A file outside that directory is named without its directory. The message of a failed `assert` names its file in the same way on every target. A build with `--debug` gives the full path of each frame's file instead. If the LLVM optimiser has turned a recursion into a loop, the recursion doesn't run out of stack, so a stack overflow is never reported for it.

On the native target, `Ghul.MethodImpl` asks for or against inlining, as it does on .NET: a function marked `NO_INLINING` is never inlined, and one marked `AGGRESSIVE_INLINING` is inlined wherever it is called. Its other options don't change anything on the native target, and the wasm target ignores all of its options.

A `wasm` build doesn't load any .NET assemblies. One library, ghul-runtime, compiled into the module from source, supplies what the .NET assemblies supply on .NET. It holds two source trees:

- `ghul-core` gives the built-in types their members, and declares the collections.
- `ghul-runtime` supplies the pipes and the rest of `Ghul`.

The `ghul` command-line tool builds a project for the `wasm` or `native` target, and fetches the library for either target. A project lists its targets in its `ghul-project.json` manifest. Build a .NET project with the .NET SDK instead:

```sh
ghul new hello --target native,wasm
cd hello
ghul run --target wasm
```

On the native target, at an instantiation where `T` is a reference type that is not itself optional, `T?` over an unconstrained type parameter is held as the reference itself, and as null if the value is absent. On .NET and wasm it is held as `Ghul.MAYBE[T]`, a presence flag and the value. An instantiation over a value type or over an optional type keeps the flag on every target, so a `find` over `int?` or `string?` elements can still tell finding an absent element from finding nothing. Converting such a value to `object?` gives null or the value on every target. Two things differ only when the value is boxed as itself, as when a type parameter bound to it is converted to `object`:

- an absent value is null on the native target, and a non-null boxed `Ghul.MAYBE[T]` on .NET and wasm
- a present value is the reference itself on the native target, so `isa Ghul.MAYBE[string](o)` is false and `o.get_type()` names the reference's type, where on .NET and wasm `o` is a boxed `Ghul.MAYBE[string]`

At an instantiation where `T` is a value type that is not itself optional, the wasm and native targets hold `T?` as they hold a written `int?`. On wasm that is a reference to the value's box, or to the struct, or null if the value is absent. On the native target it is the flag and the value, in place. Either way it is boxed, compared and hashed as `int?` is. When such a value is boxed as itself, the targets differ in two ways:

- an absent value is null on the wasm and native targets, and a non-null boxed `Ghul.MAYBE[T]` on .NET
- a present value is the boxed value on the wasm and native targets, so `isa Ghul.MAYBE[int](o)` is false there, where on .NET `o` is a boxed `Ghul.MAYBE[int]`

A type object's name, as `typeof` and `get_type` give it, differs by target. On .NET a type object is .NET's own, so it reports the CLR name: `System.Int32` for `int`, ``System.Collections.Generic.IReadOnlyList`1[System.String]`` for `typeof string[]`. On the wasm and native targets it reports the name as ghūl source writes it: `int`, `string`, `object`, `ARRAY[int]`, `Collections.LIST[int]`, `(int, string)`, `Collections.List[string]` for `typeof string[]`, the list trait, and `Box[int]` for a class declared in a file with top-level statements. So code that compares a type's name with text is target-specific; comparing type objects with `==` is not.

### the collector written in ghūl

With `--llvm-collector ghul`, a native program uses a garbage collector that is part of the core library and is compiled with the program. It is experimental, and has these limits:

- With a `ghul-runtime` older than 64.4.0, the program runs on one thread. Starting a thread throws `Ghul.NotSupportedException`. If foreign code calls the program from a second thread, the program reports the error and ends. From `ghul-runtime` 64.4.0, the program can use threads, and needs `ghul-llvm` 1.27.0 or later. The collector stops every thread that is running the program's code while it collects.
- With a `ghul-runtime` older than 64.5.0, the collector marks on one thread. From `ghul-runtime` 64.5.0, it needs `ghul-llvm` 1.28.0 or later, and it marks a heap larger than 16 MB on several threads: as many as there are processors, up to four. To choose the number of threads for a heap of any size, set `GC_MARKERS` in the program's environment. If you build the program with a compiler older than 97.20.0, the collector still marks on one thread.
- You can only use it to build a statically linked executable. The compiler reports an error if you combine it with `--library`, `--object`, `--cells`, `--session`, `--llvm-link-mode dynamic`, `--x86-allow-llvm`, `--x86-alternate`, `--x86-functions` or `--llvm-parallel-gc`. You can combine it with `--x86-codegen`, `--x86-no-llvm` or `--x86-object` if your `ghul-runtime` is 64.1.0 or later. You can only combine it with `--cell-link` if you also give `--x86-no-llvm`.
- With a `ghul-runtime` older than 64.1.0, you can't build some functions with it. `ghul-llvm` stops the build and names the function, with a message such as `parse chooses between parts of references, which the collector written in ghūl cannot follow`, or `puts a reference together from parts` in place of `chooses between parts of references`. This can happen in a function that uses values of a union such as `Result`. Changing how that function is written can help. Otherwise, build with the default collector.
- The collector doesn't keep an object that the program refers to only through a `word` in another object or in a global. Keep a reference to the object as well.
- From `ghul-runtime` 64.1.0, the collector scans the stack for references, and needs `ghul-llvm` 1.26.0 or later. In rare cases, LLVM can rewrite a loop over an array so that, while the loop runs, the function holds only an address that points before the start of the array. If the loop also allocates, and nothing else refers to the array, the collector can free the array while the loop still reads it. The default collector has the same limit.
- `Ghul.GC.collect_when_idle()` doesn't collect anything, and returns `true`.

The collector runs an object's finalizer during a later allocation, on the thread that makes that allocation. When the program ends, it writes out the text that is still waiting in an open writer, as it does with the default collector.

To test a program, set `COLLECT_EVERY` in its environment. With `COLLECT_EVERY=100`, the program collects at every hundredth allocation, and overwrites the memory of each object it frees. The program then fails soon after it uses an object that was freed too early.

## threads

On the `native` target, a thread from `Concurrency.start` is a POSIX thread that is registered with the collector. It has the stack size that `start` was given (8 MB unless the call gives another size; musl's own default of 128 KB would not hold much recursion). A stack that runs out on a thread is reported as `Stack overflow.` with the frames it was in, as on the main thread, and the process ends with the signal. An exception that a thread's body throws is caught and thrown again by `join`; its trace then shows the `join`, not where it was first thrown. On `dotnet`, `Concurrency` wraps `System.Threading.Thread`, `System.Threading.Lock`, `Interlocked` and `Volatile`, and the trace of an exception thrown again by `join` is the original one. A thread's event loop on `dotnet` is a `SynchronizationContext` that `run` installs while it runs, so .NET resumes every await made on the thread through it. Outside `run`, an await resumes as .NET's own awaits do, on a thread-pool thread. On the native target and `wasm` the loop is the thread's task scheduler. On `wasm`, which runs one thread, `start` runs an asynchronous body on the calling thread's loop.

A static constructor is guarded on the native target by one acquire load where the type is used: once the constructor has run, that load is all that happens there. A thread that reaches the type while another is running its constructor waits for it. If the constructor throws, the next use runs it again.

On the native target each thread runs its own tasks, and the continuation of an `await` on a thread is handed back to the thread that awaited. While a thread waits, in `join` or for a task's `result`, it runs its own queued work and what other threads hand back to it, and sleeps on a condition variable when it doesn't have any work. A wait throws `InvalidOperationException` only when no work is queued, no delay is pending and no other thread owes the waiting thread anything. A thread that never waits on another thread doesn't pay any cost for this.

## conditional compilation

`@IF.<name>()` before a definition or a statement keeps it only when `<name>` is on. `@IF.not.<name>()` keeps it only when `<name>` is off. The name of the target being built is on, and the other targets' names are off. So `@IF.dotnet()`, `@IF.wasm()` and `@IF.native()` give each target its own declaration. `llvm` is another name for `native`, so `@IF.llvm()` and `@IF.native()` do the same. A compiler older than 97.9 doesn't know `@IF.native()`: it leaves out the code after it in every build, without an error. `@IF.source_core()` is on for every target whose core library is compiled from source, which is `wasm` and `native`. It is off for `dotnet`. So you write a declaration that only needs the absence of the .NET base class library once:

```ghul
use IO.Std.write_line

entry() is
    write_line(target_name())

    @IF.wasm()
    write_line("a statement kept only for wasm")
si

@IF.dotnet()
target_name() -> string => "dotnet"

@IF.wasm()
target_name() -> string => "wasm"
```

`--define <name>` turns any other name on. A name that isn't turned on is off. A `--define` of a target's name, or of `source_core`, doesn't have any effect, because the target being built decides those names. Code that is left out is never compiled, so it can name things that the build does not have, such as a .NET API in a `@IF.dotnet()` declaration. To leave a whole file out of one target, write the `@IF` on the file's namespace.

## foreign functions

`@extern(module, name)` before a global function or static method without a body declares a function that the program is linked with, not one it defines. The ghūl signature is the whole declaration. The compiler doesn't read a C prototype, and you don't write a separate interface description. A call is a call to the named symbol. The declaration cannot have a body, cannot be generic, and cannot be an instance member.

```ghul
@extern("libc", "abs")
absolute(value: int) -> int

@extern("libc", "strlen")
length_of(text: string) -> word
```

The meaning of the module and the name depends on the target. So write a declaration that differs between targets with `@IF.<target>()`:

| target | module | name |
|--------|--------|------|
| dotnet | the library, as `DllImport` takes it | the entry point |
| native | the library that supplies the symbol; empty for what the C library or libghul already holds | the C symbol, spelled exactly |
| wasm | must be empty | a function the program's caller supplies |

On .NET, an `@extern` is the `DllImport` it stands for, with the platform's default marshalling. On the native target, it is a C ABI call. By default the program links statically against musl, so a library that it names must be available as a static archive built for musl. With `--llvm-link-mode dynamic` it links against the system's glibc instead, and a library that it names is the system's shared library. These options control the link, and you can repeat each of them:

- `--native-input <path>` adds an object file or archive.
- `--native-library <name>` links `lib<name>.a`, or under `--llvm-link-mode dynamic` the shared library `lib<name>.so`.
- `--native-library-path <dir>` adds a directory to search for libraries.

In a dynamic link, the linker looks for a shared library in each `--native-library-path` directory, then where the system's dynamic loader looks: its cache, `/etc/ld.so.cache`, and the standard library directories. The file linked is the one the library's soname names, such as `libz.so.1`, so only the library's runtime package needs to be installed, not its development package. A library found in a `--native-library-path` directory is recorded in the program, so the program finds it there when it runs.

A symbol that the link cannot find is reported at the `@extern` declaration that names it. A library that is named but that no call reaches is not linked.

Only values that the machine lays out in the same way on both sides can cross:

- The scalars `bool`, `char`, `byte`, `ubyte`, `short`, `ushort`, `int`, `uint`, `long`, `ulong`, `word`, `uword`, `single` and `double` cross as the C types of the same width. A C pointer that ghūl only holds and passes back, such as a handle, is a `word`.
- A `string` argument crosses as a NUL-terminated UTF-8 copy, made for the call and released after it.
- On the .NET and native targets, a reference, such as `int ref` or `word ref`, crosses as the address of the slot, so a C out-parameter such as `int *` or `sqlite3 **` writes into a local or a field. The address is valid for the call only.
- On the .NET and native targets, an `ARRAY[ubyte]` crosses as the address of its first byte, so the foreign function reads or writes the array's own bytes. The length is a separate argument that the declaration has and the caller passes, as in C. A length greater than the array's count is the caller's bug, and the length isn't checked. The address is valid for the call only, and the callee must not keep it.
- On the .NET and native targets, a reference to a struct marked `@layout("c")`, such as `TM ref`, crosses as the address of the struct, so a C function that takes a `struct tm *` reads and writes its fields. The address is valid for the call only. On .NET, a struct that the platform's marshalling cannot pass in place, such as one with a `bool`, `char` or reference field, fails at the call with .NET's marshalling exception.
- On the .NET and native targets, a pointer type such as `ubyte ptr` crosses as a C pointer, as a parameter or a result.
- On the .NET and native targets, a function type whose parameters and result are numbers or `word`, or whose result is `void`, crosses as a pointer to a C function, so foreign code can call back into the program. On the native target, its parameters and result can also be pointers, such as `ubyte ptr`. A `bool` or `char` in it is an error at the parameter. See the callback rules below.

Any other type, such as a class, a tuple, another kind of array, or another function type, is an error at the parameter. If a foreign function keeps a pointer it was given after it returns, the behaviour is undefined, as with any marshalled call. A function pointer is the exception.

The argument for a function-typed parameter must be a global function or a static method, named where the call is written: `qsort(base, count, 4w, ascending)`. A function literal, an instance method, or a function value held in a local or field is an error at the call. A pointer to a named function never goes stale, so foreign code can keep it and call it later. On .NET each function passed has one delegate, made the first time and kept for the life of the program. A callback that needs state takes it from the C API's user-data argument, a `word`, which is passed back to it:

```ghul
@extern("libc", "qsort_r")
qsort_r(base: word, count: word, size: word, compare: (word, word, word) -> int, context: word)

// on the native target: Ghul.Interop.read reads an int through the address qsort_r passes
nearest_first(a: word, b: word, target: word) -> int =>
    distance(Ghul.Interop.read[int](a, 0), int(target)) - distance(Ghul.Interop.read[int](b, 0), int(target))

distance(value: int, target: int) -> int => if value > target then value - target else target - value fi
```

An exception that leaves a callback cannot unwind through the foreign code between it and the program, so the program reports the exception and ends with status 134, and no `catch` around the foreign call runs. Foreign code can call a callback on any thread, including one that the foreign library started. On wasm a function-typed parameter is an error.

`@layout("c")` before a struct promises that its fields are laid out as C lays out a struct with the same fields: in the order they are declared, each aligned to its own size, with the padding that C puts between them. `size_of` gives the struct's C `sizeof`. The promise is about layout only, and the compiler doesn't check the fields: calling foreign code is unsafe, and the declaration has to match what the foreign code expects. A reference, such as a `string` or a class, is laid out as a pointer. A `bool` takes the size the target gives it, which is one byte on the native target, as a C `_Bool` is. A `signed char` is a `byte` and an `unsigned char` is a `ubyte`. A plain C `char` is whichever of those two the platform uses: it is signed on x86-64 and unsigned on 64-bit Arm Linux. A C pointer field that ghūl only holds is a `word`. One that the program reads through is a `T ptr`, which can be compared with `null`. `@layout` on anything but a struct, and a layout other than `"c"`, are errors. Bit-fields and C unions don't have an equivalent, and structs don't cross by value.

On the native target, an optional value such as an `int?` is laid out as the C struct `struct { bool present; int value; }`. `present` is 1 if there is a value, and 0 if the value is absent. A `T ptr?` has the same two fields, so it isn't a C pointer: if the C struct has a pointer there, declare the field as `T ptr`. An optional reference, such as a `string?`, is a pointer, which is null if the value is absent. A generic type's `T?` field is laid out in the same way if `T` is a reference type. If `T` is itself optional, as in a `Slot[string?]`, the field can hold a null as its value: the pointer is null if the value is absent, and the address 8 if the value is present and is null. What a `ref` parameter of an `@extern` function refers to is laid out in the same way.

```ghul
@layout("c")
struct TIME_PARTS is
    second: int field public
    minute: int field public
    hour: int field public
    day: int field public
    month: int field public
    year: int field public
    weekday: int field public
    yearday: int field public
    is_dst: int field public
    gmt_offset: long field public
    zone: word field public

    init() is si
si

@extern("libc", "gmtime_r")
gmtime(time: long ref, result: TIME_PARTS ref) -> word
```

On the native target, `Ghul.Interop.read` and `write` read and write a value of any type at an address, and `elements` gives the address of an array's first element. An `ARRAY[T]` of a struct holds its elements in place, one after another, as a C array of the struct does, and an array of references holds one pointer after another.

A pointer type such as `int ptr` is a C pointer on the native target and an unmanaged pointer on .NET. `cast int ptr(address)` makes a pointer from a `word`, and `cast word(p)` gives the address back. `p!` reads the value at the address, and `p! = v` writes it. `p + n` and `p - n` move a pointer by a `word` count of its elements, and `p - q` gives the count between two pointers. `p == q` and `p =~ q` compare the addresses, and `p == null` is true if the address is zero. The compiler reports an `unsafe-pointer` warning at each cast that makes a pointer, and at each read or write through one.

`cast (int) -> int(address)` makes a function value from the address of a C function, or of machine code that follows the C calling convention. Each parameter and the result must be a number, a `word`, a `uword` or a pointer, and the result can also be `void`. A `bool` or `char` is an error at the cast, as it is in a callback. The compiler reports an `unsafe-pointer` warning at the cast.

On .NET, a pointer type that is a type argument, such as the `int ptr` in `LIST[int ptr]` or in `(int ptr) -> int`, is stored as a `System.IntPtr`, because the CLR doesn't allow a pointer there. Another assembly that uses such a declaration gets a `word` in its place.

On the native target, the declaration of a function that returns a string must use a named argument to state who owns the text. A string return is an error on .NET. On wasm, a string return doesn't need a named argument. The two values are:

- `result = "copy"` copies text that the callee keeps, as `getenv` returns it.
- `result = "take"` copies text that the callee allocated, and then releases it: with the C library's `free`, or with the function that `free = "name"` names, for a library that has its own deallocator.

A null return is the absent string, so the return type is `string?`.

```ghul
@extern("libc", "getenv", result = "copy")
environment_variable(name: string) -> string?

@extern("libc", "strdup", result = "take")
duplicate(text: string) -> string?

@extern("", "sqlite3_mprintf", result = "take", free = "sqlite3_free")
format(text: string) -> string?
```

On the native target, `errno = <value>` makes the function return `Result[T, int]`, where `T` is what the C function returns. The value names the result that signals failure, and the error that the `ERROR` variant carries is the C library's `errno`, read straight after the call. So `errno = 0` means that a zero result is a failure, not that `errno` is tested for zero. `errno = "negative"` takes any negative result as failure. `errno = "set"` zeroes `errno` before the call and takes a nonzero `errno` after it as failure, whatever the result. That form is only correct for a function documented to be used that way, such as `strtol`, `readdir` or `getpriority`, because a C function can set `errno` when it succeeds. `errno` is an error on .NET and on wasm.

```ghul
@extern("libc", "close", errno = -1)
close(fd: int) -> Result[int, int]

@extern("libc", "opendir", errno = 0)
open_directory(path: string) -> Result[word, int]

@extern("libc", "strtol", errno = "set")
parse(text: string, end: word, base: int) -> Result[long, int]
```

On the native target, `variadic = n` calls a C variadic function, such as `printf` or `open`, with the parameters from the `n`th on passed as C passes variadic arguments: a `single` as a `double`, and anything narrower than an `int` as an `int`. The declaration is an ordinary one with a fixed list of parameters. To pass different types in a call, write a different declaration of the same symbol. Declarations of one symbol can differ in their fixed parameters and their result as well, and can be variadic or not: each call is made as its own declaration says. This is also true of a declaration in a library such as the runtime. `variadic` is an error on .NET and on wasm.

```ghul
@extern("libc", "open", variadic = 2)
open(path: string, flags: int) -> int

@extern("libc", "open", variadic = 2)
open_creating(path: string, flags: int, mode: uint) -> int
```

On the native target, a collection doesn't interrupt a foreign call. While it collects, the collector stops every thread that is running the program's code, but a thread that is in a foreign call goes on running it. So a blocking call such as `read`, `poll` or `accept` doesn't fail with `EINTR` because another thread started a collection. A thread that returns from a foreign call while a collection is running waits for the collection to finish. When foreign code calls back into the program, the thread runs the callback as it runs the rest of the program, and goes back into the foreign call when the callback returns. A single-threaded program doesn't pay for any of this: until the program starts a second thread, a foreign call is made directly. That leaves one gap. If a callback starts the program's first thread other than the main thread, the foreign call that the callback came from was made directly, so a collection can still interrupt a blocking call that the foreign code makes after the callback returns.

Foreign code allocates with the C library's own `malloc` and `free`. The garbage collector does not see or scan that memory. A ghūl object can hold a pointer into it, and the program that does so must release it. The reverse is not true: memory that a foreign library allocated cannot reliably keep a ghūl object alive. So objects and arrays don't cross, and you can't register anything for the library to call back into.

On wasm, the module must be empty, and the name is looked up in `options.externs`, the object that the loader's `run` takes. Each declared name must be a function in that object. A name declared more than once with different signatures is imported once for each, and the same function is called for all of them. A program that declares a name the caller does not supply fails to start, and the error names the missing function. Numbers cross as JavaScript numbers, except `long`, `ulong`, `word` and `uword`, which cross as BigInts. A string crosses as a string, as a result and as an argument. A reference or an array cannot cross, because the host cannot write through a reference or read a WasmGC array. Every `@extern` function that the program declares is imported, whether or not it is called.

## code that must not allocate

Put `@no_allocate()` before a function or a method that must not allocate memory or throw an exception, such as a part of a garbage collector or an interrupt handler:

```ghul
@no_allocate()
free_bytes(sizes: ARRAY[int], count: int) -> int is
    let total mut = 0

    for i in 0..count do
        total = total + sizes[i]
    od

    return total
si
```

A native build checks the function and everything it calls. The build fails if any of that code can do one of these, and the error names the calls that lead to it:

- allocate memory, for example by constructing an object, writing a string interpolation or making a closure
- throw an exception with `throw`. Some library types do this in their members: for example, the indexer of `VECTOR`.
- call through a function value, or call a method that isn't known until the program runs. Indexing an `int[]` can be such a call, because `T[]` is a trait. Use `ARRAY[int]` instead.
- call a C function that the build doesn't know to be safe. If the function doesn't allocate from the garbage collector or call back into the program, put `@no_allocate()` on its `@extern` declaration.
- check something inside a `try`

`ghul-llvm` looks for these after it optimizes the program, so it accepts an allocation that the optimizer removes. An unoptimized build can report one that an optimized build accepts. With `--x86-codegen`, `--x86-no-llvm` or `--x86-object`, the compiler looks for them itself, before it optimizes the program, so it can also report one that `ghul-llvm` accepts.

A check that fails in this code stops the program with status 134 instead of throwing an exception. The checks are the ones the compiler adds, such as for an index out of range, a division by zero or a null reference, and those you write with `assert` and `!`. The program writes what failed and a backtrace to standard error, and doesn't run any `catch` or `finally`, even in the code that called the function. If you give an `assert` a message that isn't a plain string literal, the program writes the condition instead.

The same function still throws an exception when other code calls it, unless you mark it as well.

On .NET and on wasm, and in a REPL session, the compiler accepts `@no_allocate()` and doesn't check it.

## functions C calls

On the native target, `@export` before a function gives it a name that C can call it by. `--object` builds a program of such functions into one object file, which a C or C++ program links:

```ghul
use Ghul.Pipes

@export()
sum_of_squares(count: int) -> int =>
    1::count |> map(n => n * n) |> sum()

@export("is_prime")
check(n: long) -> int => if n > 1L /\ 2::int(Ghul.Math.sqrt(double(n))) |> all(d => n % long(d) != 0L) then 1 else 0 fi
```

```c
#include <stdio.h>
#include "numbers.h"

int main(void) {
    printf("%d %d\n", sum_of_squares(4), is_prime(97));
}
```

```sh
cc main.c numbers.o -lm
```

`@export()` uses the function's own name, and `@export("name")` gives it another. These rules apply to the function:

- It must be a global function or a static method, with a body, and it can't be generic.
- Each parameter must be a number, a `word`, a `uword` or a pointer such as `ubyte ptr`. The result can be any of those too, or the function can return nothing. A `bool`, a `char`, a `string` and an object are errors at the parameter.
- Write the result type out. A function with `@export` and no written result type returns nothing, as with any other pragma.
- Its name in C must be unique in the program, and can't be a keyword of C or C++.

`@export` is an error on .NET and on wasm, and in a REPL session.

C can call an exported function on any thread, including a thread that C started, and several threads can be in ghūl code at once. An exception can't unwind into C, so an exception that leaves an exported function is reported and ends the program with status 134. Catch it in the function to return an error code instead. If C keeps the only pointer to a ghūl object, the garbage collector can release the object, so keep a reference to it in ghūl code, such as in a map from a number that C holds.

`write_line` has its own buffer, separate from the one `printf` uses, so the two don't appear in the order the program wrote them unless you flush each one.

### objects

`--object` writes the object file that `-o` names, which must have the extension `.o`, and a C header beside it with the extension `.h`. The header declares each exported function, and both C and C++ accept it. It uses the types of `<stdint.h>`: `int` is `int32_t`, `uword` is `uintptr_t`, `ubyte ptr` is `uint8_t *` and `byte ptr` is `char *`. A pointer to a struct is `void *`.

The object holds the whole runtime, including the garbage collector, so a C program needs only the object and these libraries:

- `-lm`, if the program uses mathematical functions
- each library that `--native-library` names, which the compiler doesn't link into an object. The comment at the top of the header lists them.

An object doesn't have an entry point, so top-level statements, a function named `entry` and `@entry` are errors. These limits apply to linking it:

- The object is for glibc 2.35 or later. It doesn't link with musl.
- A program can link only one such object. A second one is a link error that names `$ghul_only_one_object_per_program`. Put all the functions C calls in one object instead.
- The object links into an executable, not into a shared library.
- With `-static`, pass `-Wl,--eh-frame-hdr` as well. Without it, an exception that ghūl code catches ends the program instead.
- The runtime handles `SIGSEGV` and other fatal signals, and the garbage collector uses `SIGPWR` and `SIGXCPU`. Don't block those two on the main thread.

`cc` adds the whole object to the program. To leave out the parts of the runtime that the program doesn't use, pass `-Wl,--gc-sections`.

### an executable with `main` in C

Without `--object`, if a program has an `@export` function and doesn't have an entry point, a native build links an executable whose `main` is in a C object that `--native-input` names. Such an executable is linked as any other native program is: statically against musl, or against glibc with `--llvm-link-mode dynamic`. If the program has an entry point as well, the link fails with `duplicate symbol: main`.

## what differs on the wasm target

On the `wasm` target, a .NET API exists only if the core library declares it. If a program calls any other .NET API, the compiler reports a name-not-found error, as for any other missing name. A construct that the `wasm` target can never support is reported where it is written:

- a pointer type, as `pointer types not supported on the 'wasm' target`
- a cast from an address to a function type, as `a cast from an address to a function type not supported on the 'wasm' target`
- an `IL.` pragma, which states a fact about an assembly, as `pragma 'IL.name' not supported on the 'wasm' target`
- a mutable local that a closure captures, passed by `ref`, as `on wasm, 'n' cannot be passed by reference because a closure captures it`, and a method that can change a struct, called on a captured struct local, as `on wasm, a method that can change 'c' cannot be called on it because a closure captures it`. Both are reported where the call is written, with a help message that says to use a local of its own or a copy and assign the result back. On `dotnet` and `native` the callee's write reaches the closures, with `ghul.runtime` 42 or later

A construct that the target will support, but cannot generate code for yet, is reported at the function that contains it, as `code generation for <construct> is not supported on the wasm target`.

Not yet supported on the `wasm` and `native` targets:

- `decimal`
- an interpolated number with a format other than the standard formats `D`, `E`, `F`, `G`, `N`, `R` and `X`, or a custom pattern of `0`, `#`, `.` and `,`
- an interpolated enum with any format

A program run by Node reads and writes the real file system through `File`, `Directory` and the readers and writers over a file, as a .NET program does. A web page doesn't have a file system. There, these types use a file system held in memory, which starts empty and holds what the program writes, and each file written is passed to the page. Under Node, a caller of the loader can also supply the program's files, or a sink for the files it writes, and these are then held in memory. `Path` works as it does on .NET. Standard input and output are read and written as on .NET. When standard output is not a terminal, the Node loader holds it and writes it in 64 KiB pieces. Held output is written before a read from standard input, a write to standard error, a process start or a flush, and when the program ends, however it ends.

Reflection on the `wasm` and `native` targets is a subset of .NET reflection, with the same names and meanings:

- a `Type`'s fields, properties, constructors, base type and generic arguments, and among its attributes the one that the compiler puts on a union. A program's own attributes are not reported: `get_custom_attributes` doesn't return any of them
- `FieldInfo`, `PropertyInfo`, `ConstructorInfo` and `ParameterInfo`
- `Activator.create_instance`
- `Assembly.get_entry_assembly().get_types()`, which lists the program's own types other than traits and generic types, the types marked `@reflected()`, and a type for each namespace whose global functions are described, named `<namespace>.$globals` as on .NET. Under `--rtti-roots` it lists the classes holding the program's tests and the types marked `@reflected()`, with the `$globals` type of each namespace whose global functions include tests or that is marked `@reflected()`. In a program that loads more code compiled with `--cell-link`, the list also includes the types of each cell loaded so far.
- a `Type`'s `get_methods`, `get_method(name)` and `get_method(name, types)`, and a `MethodInfo`'s `get_parameters`, `declaring_type`, `return_type` and `invoke`, with a null instance for a static method. Each overload is its own `MethodInfo`. `get_method(name)` throws `Ghul.Reflection.AmbiguousMatchException` if the name is overloaded, and `get_method(name, types)` matches the parameter types exactly.
- `Ghul.Reflection.get_type(name)`, `Ghul.Reflection.get_function(name)` and `Ghul.Reflection.get_function(name, types)`, which find a type, and a global function as a static `MethodInfo`, by the name the source gives it, such as `Ghul.Math.abs`. They work the same on every target, and ignore an assembly that qualifies a type's name.
- `Ghul.Reflection.optional_underlying_type`, which gives the type an optional type holds
- an enum's names and values, through `Ghul.Enum`

The methods described are a type's tests, and the other methods it declares: those of the program's own types, and those of a library type marked `@reflected()`. Global functions are described in the same way, as static methods of their namespace's `$globals` type: the program's own, and those of a library namespace marked `@reflected()`. The compiler doesn't describe these: a method or global function with type parameters of its own, one that takes an argument by reference, one that takes more than six arguments, an operator, a property's accessor, and a global function that the target computes where it is called, such as `Ghul.Math.sqrt`. Under `--rtti-roots`, only the methods of a type marked `@reflected()` and the global functions of a namespace marked so are described.

Fields and properties are reported as declared. So an auto-property `x` is reported as the property `x` and its backing field `$x`. On both targets, the compiler puts an attribute on a union that lists the union's variants, and `get_custom_attributes` returns it among the union's attributes. The compiler describes the program's types only when it builds with `--rtti`, which adds code for each type. Reflecting on a type in a build without `--rtti` throws `NotSupportedException`. With `--rtti-roots`, the compiler describes fewer types. It describes the types marked `@reflected()` (a class, struct, trait, union or enum; a namespace can be marked too, for its global functions), and the types their descriptions reach: bases, the types of fields, properties and constructor parameters, type arguments, array elements, and, for each value that a described type holds, the classes that extend or implement that value's type. A value held only as `object` is described only when its own type is reached some other way. You can give `--rtti-include <name>` more than once. With it, the compiler describes the namespace or type you give it in the same way as one marked `@reflected()`: a namespace's global functions and types, and a type's methods. Use it to reach a library's functions, such as `--rtti-include Ghul.Math` for `Ghul.Reflection.get_function("Ghul.Math.abs", [typeof int])`. `--rtti-include '*'` includes every namespace and type, the libraries' included. An argument that is not a namespace or a type is an error, and `--rtti-include` implies `--rtti`. If you can't set the compiler's options, as in the browser playground, you can ask for the same thing in a source file: `@@rtti()` at the top of a file turns on `--rtti` for the whole build, and each string it is given is included as `--rtti-include` includes one, as in `@@rtti("Ghul.Math")`. On `.NET`, `@reflected()`, `--rtti-include` and `@@rtti()` don't have any effect.

`@test()` marks a method or a global function as a test, for a test runner to find through reflection and call. A test doesn't take any arguments and returns nothing. An instance test is called on a new instance of its class, so the class must be a class that isn't abstract or generic, with a public `init()` that doesn't take any arguments. Tests in a struct are not supported yet. On `.NET` a test carries the attribute `Ghul.TEST_ATTRIBUTE`, and a runner finds it among the entry assembly's types. The runner finds global tests as static methods of each namespace's `$globals` class. On `wasm` and `native`, a build with `--rtti` or `--rtti-roots` describes each test, with the attribute among the method's `get_custom_attributes`. Under `--rtti-roots`, a class described only because it declares tests is described only as far as a runner needs: its tests and its public constructor that doesn't take any arguments. The tests of a source library compiled into the program are not the program's, and are not described.
