# ghūl: sessions and submissions

Read this file when you are working on the REPL, a notebook kernel or the playground. It continues sections of [GHUL.md](../GHUL.md), the language reference, under the same headings. GHUL.md is loaded with every session. This file is not.

## namespaces and `use`

`--submission <name>` compiles the file as one step of an interactive session. A step is the unit that a read-eval-print loop compiles. The file's namespace is `<name>`, not a namespace private to the file. A later step is compiled separately, against this step's assembly, and uses this step's definitions with `use <name>.thing`.

The steps of a session behave as one file. A step compiled with `--reference` naming an earlier step's assembly can use that step's underscore-named globals and types, as well as its public ones, as a later part of the same file could. An underscore-named member is still private to its class. This needs `ghul.runtime` 21.4.0 or later. With an older runtime, the underscore names of earlier steps are not visible.

`--session-step <n>` tells the compiler where a submission comes in its session, counting from 1. The compiler writes the number into the submission's assembly. A later step that imports a function of the same name from several earlier steps uses these numbers to decide which function a call means:

- If two of them take the same arguments, the call uses the one from the latest step. A later step's definition replaces an earlier one.
- A function that takes other arguments stays an overload, so a later step can add `f(s: string)` beside an earlier step's `f(x: int)`.
- A function a step defines shadows a function from a library that takes the same arguments, as a namespace's own declaration does.
- If neither of two functions that take the same arguments comes from a step of the session, a call that fits both is an `ambiguous-call` error, as it is anywhere else.

If an earlier step's assembly doesn't record its step, the compiler can't order it against another step. A call that fits functions from two such steps uses the one it finds first, as earlier compilers did, and the compiler reports a `duplicate-overload` warning.

The synthesised entry returns the value of the file's final expression to the code that runs it. When the file ends with a statement that doesn't have a value, the entry returns nothing.

A class or trait declared in a step is closed, as anywhere else. So the compiler narrows a hierarchy declared across a session, and checks it for exhaustiveness, exactly as it does a hierarchy declared in one file. The else edge of an `isa` test reaches the sibling, and a `case` that covers every subclass doesn't need an `else`. A session adds one thing: a later step can extend such a type, which an ordinary consumer cannot. A step compiled with `--reference` naming an earlier step's assembly can subclass a closed class that the earlier step declared, and can implement a closed trait that the earlier step declared, because the steps are one program written in parts. Unions are not affected, because a union can never be extended.

So an earlier step's compiled code can have a view of a hierarchy that a later step has made incomplete. A submission build adds two checks for this:

- A narrowing that reached its type by excluding every other alternative is checked where the value is used. A value of a type added later throws `Ghul.InvalidCastException`, which names both types. The value is never used as a type it is not.
- A `case` that covered every alternative, and so doesn't have an `else`, throws `Ghul.AssertFailedException` when no arm matches. It never continues without running an arm.

The compiler emits these checks only under `--submission`. In an ordinary build, the compiler knows every alternative, so it doesn't emit either check.

A top-level `let` whose initializer names the variable it declares, as `let total = total + 1` does, reads the variable of that name declared by an earlier step, when the file imports it. A step uses this to redefine a name in terms of its old value. In any other place, and in a submission that doesn't have such an import, the name doesn't exist inside its own initializer, and reading it is an error. A submission is built with `--library`, because the session's host decides when its entry runs, not the runtime.

`--cells` builds a whole session as one program. Every file without a namespace is a cell, and the cell's namespace is its file name. So a later cell uses `cell1.thing` with `use cell1.thing`. A cell's top-level statements become `cell1.entry(args, env)`, which returns the value of the cell's final expression, or nothing when the cell ends with a statement that doesn't have a value. A cell is never the program's entry point. The program declares its own entry point, which calls each cell's entry in the order that the session ran the cells.

You name the cells on the command line in that same order, and that order is each cell's step: a later cell's function replaces an earlier cell's function that takes the same arguments, as with `--session-step`. The compiler infers the types of a cell's variables as it compiles the cell's statements. A later cell can read one of these variables only if its type is already known. A cell can define a variable in terms of an earlier cell's variable with the same name, as a submission can.

A build with `--cells` or `--session` also writes each cell's importable names next to the output, as `<stem>.cells.json`. The file has one entry for each cell. Each entry holds the cell's namespace name, and the public types, global functions and global variables that a later cell can write after `use cellK.`, listed under `exports`. The names of the global functions are also listed under `functions`, because a later cell can import a function from every cell that defines it. Underscore names are included, because a later cell of the same session can use them. A host that cannot read an assembly from the build builds its prelude from this file.

The entry also describes each global function, with its overloads, under `signatures`. With this, a host can complete a call, or make one from words that you type:

```json
{"name":"copy","label":"copy(from: string, count: int) -> void","doc":"Copies a file.","parameters":[
  {"name":"from","type":"string","sequence":false,"attributes":["Files.FilePath"]},
  {"name":"count","type":"int","sequence":false,"attributes":[]}]}
```

- `label` is the function's signature, and `doc` is its `///` comment. The compiler leaves `doc` out if the function doesn't have a comment.
- `type` is `string`, `object`, `bool`, `int`, `long`, `single`, `double` or `decimal`. For any other type it is `other`. The type of an optional parameter is given without the `?`.
- `sequence` is `true` if you can pass an array literal, as you can for `string[]` or `string{}`. `type` is then the type of its elements.
- `attributes` lists the attributes on the parameter by their classes' full names, with the namespace.

`--report-namespace <name>` adds an entry for the namespace `<name>` of a library that the cells use. It comes before the cells' entries, and doesn't include underscore names. You can give the option more than once.

When a cell declares a type again that an earlier cell declared, its entry also lists that type under `replaced`, with the earlier cells' exports that still use the earlier definition under `users`, as in `"replaced":[{"name":"Shape","users":["area","shapes"]}]`. A host uses this to tell you which earlier definitions still work with the old type. The entry doesn't have `replaced` when the cell doesn't declare any earlier type again.

`--session` builds the cells as `--cells` does, and adds what a cell's code needs to stay correct while later cells are added. A session keeps its earlier cells in use while it adds later cells. Each cell was written against the hierarchy that the cells before it declared. So the compiler makes a closed-hierarchy decision in a cell's code over the alternatives that those earlier cells declare. A `case` that covers every alternative that its cell could see is exhaustive. The else edge of an `isa` test narrows to the one alternative left.

An alternative that a later cell declares is checked at run time, exactly as in a submission build:

- The `case` throws `Ghul.AssertFailedException` when no arm matches.
- A narrowed value is checked where it is loaded, and throws `Ghul.InvalidCastException`, which names both types.

A plain `--cells` build doesn't add these checks, because it compiles the whole session as one view.

In a session, the compiler also treats classes as open when it reasons about dispatch. The compiler treats a call to a method that isn't overridden as a call to a method that a later cell could override. So a session's classes don't get two things that an ordinary closed class gets: the store-free proofs, and narrowings that last across calls.

Unions and their variants are the exception. A type can't inherit from a union, and a later cell can't add members to an earlier cell's union or variant with `partial`, or implement a trait for one with `impl`: the compiler reports an error where the block is written. So in a session the compiler keeps the store-free proofs and the narrowings that last across calls for a union's methods, as it does in an ordinary build.

A promise to be `pure` also binds later cells. A cell can declare a `pure` class, an operator such as `=~`, or a method that overrides a `pure` one, under the same rules as in an ordinary build. The compiler judges the promise against the overrides that exist so far. If a later cell then overrides a method that the promise depends on, that override must be provably store-free. Declaring it `pure` isn't enough, unless the overridden method is itself declared `pure`. Otherwise the compiler reports an `impure-override-of-pure` error at the override in the later cell. A class that you declare `open` keeps the stricter rule that it has in an ordinary build: you must declare each member that can be overridden `pure`.

Properties without a body are another exception. When a cell reads a property such as `label: string?`, the compiler relies on the read not storing anything, so `if s.label? then s.label.length` compiles as it does in an ordinary build. A later cell can override the property, but its getter must be declared `pure` or be provably store-free. Otherwise the compiler reports an error at the override. This doesn't apply to a class that you declare `open`.

The cells are compiled against the cells before them only for these closed-hierarchy decisions. A name that any cell declares is visible to every other cell, as under `--cells`.

`--cell-link <n>` builds one cell of a session whose cells are separate objects. Each cell is compiled on its own, and loaded into one running process after the cells before it. This is for the native target, with `ghul-llvm --emit=cell` and its cell host.

- The `n` cells named before the last cell are the cells already loaded. The compiler reads their sources to learn what they define, and doesn't emit any of their code. It names their functions, variables, classes and descriptors as externals, which the loader resolves when it loads this cell.
- `--cell-name <name>` makes every file after the first `n` cells part of one cell, whose namespace is `<name>`. Without it, each file is a cell. The files follow the same rules as the files of an ordinary program: only one can have top-level statements, and a file can't use another file's top-level variables, or its functions whose signatures are inferred. The compiler also uses `<name>` in place of the source file's name for the `.symbols` file, and in `<stem>.cells.json`. A cell that you name can't be an earlier cell of a later build, because each of the first `n` files is a cell of its own.
- `--cell-program`, with `--cell-name`, compiles the named cell as a whole program that uses the earlier cells. The compiler applies the rules for a program and reports what it reports for one. For example, the top-level statements can use `await`, a missing entry point is an error, a class can't be overridden by a later cell, and the compiled program doesn't write the value of its last expression. Definitions outside a namespace go in the root namespace, and not in one that is named after the cell, so two programs in one process can define the same names. The builds that one `--fork-server` runs can each have this option or not, so one server can compile both cells and programs.
- A later cell can call a function whose signature an earlier cell inferred. The function keeps the signature that the earlier cell inferred from its own code, and a call in a later cell doesn't change it.
- The compiler reports warnings only for the last cell, because it reported the earlier cells' warnings when it built each of them. A warning that the compiler reports while it reads a file, such as for a deprecated octal escape, is reported again.
- The last cell's definitions are exported for later cells. Its entry is the entry that the host runs.
- A cell can start with a `namespace` line, or have namespace blocks. Those namespaces go inside the cell's namespace, so if `shapes.ghul` starts with `namespace Geometry`, a later cell writes `use shapes.Geometry.SQUARE`.
- A cell that only defines things doesn't have an entry to run, and the compiler doesn't report a missing entry.
- A cell's final expression is not returned as an exit status. When the final expression has a value, the entry writes the value to standard output as `Ghul.inspect` shows it. The value follows one byte U+0002 at the start of a line, and is followed by a newline. A host or front end finds the value by that mark.
- If the host asks for the session feature `counted-value`, the entry instead writes these in one write: U+0005, the value's length in UTF-16 code units as ten decimal digits, a colon, the value, and a newline. The host reads exactly that many code units, so the value can span lines, and output from a thread that the cell started can't appear inside it.
- The cell's entry in `<stem>.cells.json` also has a `type`, which is the type of that value as ghūl source writes it, such as `"type":"int[]"`. The compiler leaves it out if the final expression doesn't have a value, if the value is a function, or if the only type the expression has is `object?`. If the declaration of that type has attributes, the entry also lists their classes' full names, as in `"value_attributes":["Files.Listing"]`. For an optional type, these are the attributes of the type without the `?`.
- A source library that the cells share, such as ghul-runtime, is not a cell. A cell includes the parts of the library that it uses and that the cells before it don't define, and uses the earlier cells' copies of the rest. So a library class, and a generic type instantiated with the same type arguments, are one type in every cell.
- With `--llvm-output`, the compiler writes the names of the shared definitions that a cell includes to `<cell>.symbols`, in the same directory as the cell's output. `<cell>` is the cell's source file name without its extension. When the compiler builds a later cell into that directory, it reads the earlier cells' files to find out what is already loaded. If a file is missing, the compiler includes those definitions again, and the first copy that was loaded is the one used.

`--cell-link` implies `--session`, so the rules above apply. Its types and classes follow the rules of a build whose classes a later cell can extend. A later cell can subclass a class that an earlier cell declared and override its methods, and code compiled earlier dispatches to the override. Everything that the cells print, hold and change lasts as long as the process does.

These are not supported across cells, and each is reported where it is written:

- a type test or cast against an array type
- a call to a trait method that is itself generic

A later cell can override a class's generic method, and calls that the later cell makes run the override. Code that an earlier cell compiled can't run it, because the override wasn't there to compile for the call's type arguments. The runtime throws a `NotSupportedException` that names the method.

`--cell-link 0` compiles the first cell.

### cells that the compiler links

With `--x86-no-llvm` and `--llvm-collector ghul`, the compiler links each cell into an executable, so the build doesn't run `ghul-llvm`. It is experimental, and is for a system that holds a session in one process and loads each cell into it, on x86-64 only.

- The first cell is an ordinary program. It holds the parts of the runtime that every cell shares, including the garbage collector, and is the one that loads the others. It needs `ghul-runtime` 64.6.0 or later. Write what it runs as top-level statements, not as an `entry` function. If it declares an `entry` function, the later cells' statements don't run.
- Each later cell needs `--x86-base <address>`, the address that it is linked for. Choose an address range that the process doesn't use, within 2 GB of everything loaded before it.
- The compiler writes `<cell>.symbols` in the same directory as the cell's executable. Each line has the address of something that the cell defines, as 16 hexadecimal digits, then a space and its name. When the compiler builds a later cell into that directory, it reads the addresses from there, so keep the files, and load each cell at the address it was linked for.
- To load a later cell, map its segments, then give your unwinder its unwind table, which is the `PT_GNU_EH_FRAME` segment, then call its entry point. The entry point is a C function that doesn't have parameters, and returns an `int`. It tells the collector about the cell's variables, then runs the cell.
- Never unmap a cell, because later cells and the collector still use it.
- A later cell can only call the C functions that the first cell links.
- The builds that one `--fork-server` runs can each give a different `--x86-base`, and a different `--optimise` level, which only applies to the cell's own code. For example, you can optimize programs, but not the short cells that somebody types.
- `--undeclared-library <name>` names a source library that the project doesn't list as a dependency. The program can't use the library: the compiler reports an `undeclared-library` error for a name that only that library declares. The program can use the same names for its own types and functions, and the other libraries can still use the library. Use the option if you compile every program with the same set of libraries, but each project lists the ones that it uses. You can repeat the option, and the builds that one `--fork-server` runs can each name different libraries.
- `--first-cell-symbols <path>` names the first cell's `.symbols` file, if it isn't in the directory of the cell's output. Give it to every build of a later cell. If you give it to a `--fork-server` too, the server reads the file once, when it starts, instead of for each cell. Restart the server if you build the first cell again.
- A `--fork-server` reads all the library files again before each build, to see whether one changed. With `--unchecked-libraries`, it doesn't. Restart the server when a library file changes, because it otherwise goes on using the library as it was.

`build/cell_loader.ghul` is a first cell that loads the others on Linux, and `build/x86-cells.sh` tests cells with it.

## keeping each cell's value

`--cell-value <name>` works with `--submission`, `--cells` and `--cell-link`. With it, a cell whose final statement gives a value also declares a top-level variable called `<name>` in its own namespace. The cell stores the value there, at the value's own type, when its entry runs, so a later cell can read it:

```
// cell 1
40 + 2

// cell 2
use `1 = cell1.kept

`1 * 2
```

Here the cells are built with `--cell-value kept`, and `` `1 `` in the second cell is the first cell's value, the `int` 42.

- The compiler declares the variable only if the cell's final statement gives a value whose type is known: not a statement such as a `let` or a call that doesn't return a value, and not a bare `null`. A later cell that reads the variable from a cell that didn't declare it gets the error `cell-value-not-kept`.
- The host chooses the name, so a cell can't declare it for something of its own. If a cell declares a variable, function or type with that name, the compiler reports `cell-value-name-taken` at the declaration.
- Each cell's value is held for as long as the session runs, the same as the cell's own top-level variables.

## what a compiler can do for a session

A host that runs cells asks the compiler what it can do, rather than comparing version numbers. `--session-capabilities`, given on its own, prints names on one line, separated by spaces, and exits with status 0. A compiler from before 97.5.0 doesn't know the option: it reports an unknown option and exits with a nonzero status, and the host reads that as a compiler that can't do any of these things.

The host then passes the features that it can read in `--session-features`, as names separated by commas. The compiler ignores a name that it doesn't have, so a host can name features that only a newer compiler has.

A name is never removed or given another meaning. A later compiler only adds names.

| name | meaning |
|---|---|
| `json-diagnostics` | the compiler takes `--json-diagnostics`, and writes its diagnostics as JSON records |
| `cell-value` | the compiler takes `--cell-value <name>` (see 'keeping each cell's value') |
| `session-step` | the compiler takes `--session-step <n>` with `--submission` |
| `fork-server` | the compiler takes `--fork-server`, and serves a session's cells from one process; only a compiler built for the native target lists it |
| `counted-value` | a feature: with `--session-features counted-value`, a native cell's entry writes its value with its length, as described under `--cell-link` |
| `check-ending` | the compiler takes `--check-ending <file>`, which prints what `--check-complete` prints, then, after a space, the kind of statement the source ends on: `expression`, `loop`, `let`, `assignment`, `function`, `definition` or `statement`. It prints the kind only when the source is complete and has a statement |
