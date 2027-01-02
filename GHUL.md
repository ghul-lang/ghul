# ghūl language tutorial and reference

ghūl is a statically typed, general-purpose programming language. It targets .NET 10, WebAssembly and native executables. It is a hobby project, and the ghūl compiler is written in ghūl. On .NET, the compiler produces ordinary assemblies and NuGet packages, and ghūl code can use any .NET library. The WebAssembly and native targets use ghūl's own library. The [compilation targets](#compilation-targets) section says what each target supports.

ghūl is a conventional language with an unusual syntax. The syntax comes from ALGOL 68 and Pascal. Keywords delimit blocks; ghūl doesn't use braces, and indentation doesn't have any meaning. Keywords come in pairs, and the closing keyword is the opening keyword spelled backwards: a class or function body is `is` ... `si`, a conditional is `if` ... `fi`, and a `try` block ends with `yrt`.

This file is a condensed reference in one file. The full documentation is at <https://ghul.dev>, with one page per topic. Setup instructions are at <https://ghul.dev/getting-started.html>. Each section below links to the ghul.dev page for its topic.

## the mistakes most often made

These mistakes cost the most rework. A section below explains each one. The last one is explained in the targets file.

- **.NET members are `snake_case`.** Write `s.length`, `list.count` and `builder.append(x)`. `s.Length`, `list.Count` and `builder.Append(x)` are errors. The compiler converts .NET names, and renames a few whose converted spelling reads badly: `double.is_nan`, with `is_na_n` still accepted for now.
- **The maths functions are in `Ghul.Math`, imported by `use default`.** Write `sqrt(x)`, `floor(x)` and `pi`. `System.Math.sqrt(x)` still compiles, as .NET interop.
- **You must import `write_line`.** Write `use IO.Std.write_line` before the code that calls it. Or start the file with `use default`, which imports `write_line`, `read_line`, the pipes, the collections and the maths functions.
- **Strings don't have a `+` operator.** Join strings with interpolation: `"{a}{b}"`.
- **`==` on a `string` compares references.** Compare text with `=~`. Use `==` for scalars, enums and references.
- **Numbers widen to a wider number, never to a narrower one.** `1 + 2.5` is `3.5`, and an `int` passed to a `double` parameter, stored in a `double` local, field or element, or returned where a `double` is declared widens to `double`; `if c then 1 else 2.5 fi` and `[1, 2.5]` are `double`. `int` widens to `long`, `single` and `double`, `long` to `single` and `double`, `single` to `double`, and an `int` or `long` widens to `bigint`. Nothing else converts implicitly: `let n: int = 2.5`, `decimal` and the small and unsigned types need `double(n)` or `cast`, and `==` never widens. A big integer is a `bigint`, written with the `n` suffix, and a complex number a `complex`, written `3r + 4j`. Do not use `System.Numerics.BigInteger`.
- **ghūl doesn't have `new`.** Construct a value by calling its type: `Box(42)`, `LIST[int]()`. `new` is an ordinary identifier.
- **The closing keyword of a block mirrors its opening keyword**: `is` ... `si`, `if` ... `fi`, `do` ... `od`, `case` ... `esac`, `try` ... `yrt`. ghūl doesn't use braces.
- **A bare `let` is immutable.** You can reassign a local declared `let count mut = 0`.
- **You must narrow an optional `T?` before you use it as a `T`.** Narrow it with `if x?` or `if let v = x`, or assert that it is present with `x!`.
- **You don't need a semicolon at the end of a line.** A semicolon separates two statements on one line.
- **On WebAssembly and native targets, a .NET API exists only if the core library declares it.** These targets do not support `decimal`. See [what differs on the wasm target](docs/targets.md#what-differs-on-the-wasm-target).

## the rest of the reference

GHUL.md covers the language that ordinary programs use. Seven further files cover the detail that specialised work needs. They are not loaded with this file. Read the file that matches your task.

| file | covers | read it when |
| --- | --- | --- |
| [docs/narrowing.md](docs/narrowing.md) | narrowing in depth: heap facts and crossings, `pure` and `stable`, getters, closure-assigned locals, nested optionals and `Result` coalescing | you need to know why a value is or is not narrowed, or you are changing the compiler's flow analysis |
| [docs/generics.md](docs/generics.md) | argument packs, variance, generic-math operator imports, open generics in `typeof`, `size_of` | you are writing generic library code |
| [docs/async.md](docs/async.md) | the awaiter pattern, task-like return types and their builders, asynchronous function literals, time limits and cancellation | you are writing a coroutine library or a custom task type, or you want to cancel asynchronous code |
| [docs/sessions.md](docs/sessions.md) | `--submission`, `--cells`, `--session` and `--cell-link`, and the checks each one adds | you are working on the REPL, a notebook kernel or the playground |
| [docs/dotnet.md](docs/dotnet.md) | the core type names, attributes and pragmas (`@intrinsic`, `@trusted_store_free()`, `@widening()`, `@widen_operands()`, `@widened_form()`, `@finalizer()`, `@reassociate()`), `DllImport`, `StructLayout`, `IL.name`, operators declared by .NET types | you are calling .NET libraries beyond the common cases |
| [docs/targets.md](docs/targets.md) | what each target supports, conditional compilation, what differs on wasm, `@extern` on each target, `@no_allocate()`, `@export` and objects for C, the options for a native build | you are building for WebAssembly or native executables |
| [docs/details.md](docs/details.md) | access policy flags, file-level pragmas, doc comment rules, `cast` target inference, synthesised equality and `@equality()`, `@Flags()` operators, `partial` and `impl` blocks, `@precedence`, `Displayable` | you need a specific rule |

## naming conventions

ghūl keywords are lowercase. Identifiers follow a naming convention, and the compiler checks part of it:

- `snake_case`: variables, functions, methods, properties
- `PascalCase`: namespaces, traits, abstract classes, exception classes, unions, enums
- `UPPER_SNAKE_CASE`: union variants, enum members
- either: concrete classes and structs

You can write the name of a concrete class or struct either way. The standard library uses `UPPER_SNAKE_CASE` for a concrete type that has an abstract alternative you may prefer (`LIST`, `MAP`, `SET`), and `PascalCase` for one without an abstract alternative (`StringBuilder`, `Random`, `DateTime`); the .NET types that ghūl renames follow the same rule. Every other .NET type keeps its .NET name. Example code and most programs use `PascalCase` for their own types (`Order`, `Point`).

A name of more than one letter is `PascalCase` only if it has a lower-case letter, so an all-caps word such as `TREE` is `UPPER_SNAKE_CASE` and not `PascalCase`. A single capital such as `T` is both.

An exception class is `PascalCase`, whether or not it is abstract. An exception class is `Exception` or any class that derives from it, directly or indirectly. You name an exception class where you throw the exception and where you catch it. Every exception imported from .NET is already `PascalCase`.

A `static` field or property can be `snake_case` or `UPPER_SNAKE_CASE`, because it reads as a named constant. A property with an expression-bodied getter and without a setter (`NAME: string => "x"`) can also be either. A property with a block getter or with a setter must be `snake_case`.

A leading underscore (`_name`) makes a declaration non-public. ghūl doesn't have a `public` or `private` keyword for this; the name carries it. A name that starts with an underscore is **private to the assembly that declares it**. Code in another assembly can't use it, and a reference to it from another assembly is a compile error.

The compiler warns when a declaration in ghūl source does not follow the convention for its kind. Each rule has its own slug. You can suppress each slug per declaration, per file, or for the whole project:

- `non-snake-case-name`: variables (including `let`, `for` and `catch` locals, and function arguments), functions, methods, properties.
- `non-pascal-case-name`: abstract classes, exception classes, traits, unions, enums.
- `non-upper-snake-case-name`: variants and enum members, and a concrete class or struct whose name isn't `PascalCase` or `UPPER_SNAKE_CASE`.

*More detail on this section: [language details](docs/details.md#naming-conventions).*

## namespaces and `use`

See <https://ghul.dev/definitions.html#namespaces>.

A namespace groups definitions. A namespace definition is the keyword `namespace`, a name, and an `is` ... `si` body:

```ghul
namespace MyApp.Utilities is
    class HELPER is
        ...
    si
si
```

Namespaces nest. A dotted name (`namespace Outer.Inner is ... si`) is shorthand for one namespace nested in another. A namespace definition is one *instance* of its namespace. The compiler combines all instances of a namespace across every source file. So a definition in one file's `namespace Example` block is visible, without qualification, in every other `namespace Example` block in the project.

`Ghul` and every namespace under it, such as `Ghul.Internal`, belong to the core and runtime libraries. If a program declares a namespace there, the compiler reports the warning `reserved-namespace`.

A namespace can cover a whole file. Write `namespace` and the name without an `is` ... `si` body, and everything after it in the file is inside the namespace:

```ghul
namespace MyApp.Utilities

use IO.Std.write_line

class HELPER is
    ...
si

entry() is
    write_line("ready")
si
```

A whole-file namespace must be the first declaration in the file, after any `@@` pragmas. You can't nest it inside another namespace. An `is` after the name still opens a namespace block, whether it is on the same line or a later one. A `use` written after a whole-file namespace declaration applies to the rest of the file.

A file without a namespace declaration puts its definitions in the root namespace, which every file shares. A name defined there can't be the name of a namespace a referenced library declares, such as `Json` or `IO`: to use such a name, give the file a whole-file namespace of its own.

A file without a namespace declaration can contain statements at the top level of the file, and so can a file whose namespace is a whole-file namespace. These top-level statements run in source order as the program's entry point, so a short program doesn't need an `entry` function. You can mix top-level statements with global definitions. A global definition is visible everywhere in the file, wherever it appears. A file with top-level statements cannot declare a namespace block. Top-level statements can `await`, and the program then ends when the last of them finishes, as described under [asynchronous code](#asynchronous-code).

In a file with no namespace declaration, or whose namespace is a whole-file namespace, if a function leaves any type out of its signature, the compiler infers the missing types from the file. Such a function is called a function whose signature is inferred. That includes a function without parameters or a return type. The compiler infers its argument types from its calls in the file and its return type from its body. A type you write in the signature stays as written. The file's functions can call each other in any order, including recursively, whether their signatures are inferred or written. The top-level `let`s a function uses take their types from those uses too:

```ghul
let seen = SET()

_visit(n) is
    seen.add(n)
si

_visit(3)
write_line("{seen.count}")
```

A function without a return type returns what its body produces. An `=>` body returns its expression. An `is` body returns what its `return`s and `yield`s give, and the value of its last statement, as an `if`, a `case` or a `( )` block does:

```ghul
halve(x: int) => x / 2

scaled(factor, x: int) is
    let y = x + 1
    factor * y
si

sign(x: int) is
    if x < 0 then return "negative" fi
    return "non-negative"
si

label(name: string, value) -> string => "{name}={value}"
```

If a function gives a type for every parameter but doesn't have a return type, it doesn't return the value of its last statement. So if such a function ends in a call that returns a value, such as `seen.add(n)`, it returns nothing. The compiler still infers its return type from its `return`s, as `sign` above shows. Without a `return` or a `yield` it returns `void`, as in a namespace block, and any file can call it.

In a file with a namespace block, a function without a return type returns void, its return type isn't inferred, and every parameter needs its type. So does every function in a build with whole-file inference turned off (`--no-whole-file-inference`).

A function whose signature is inferred is a global like any other, but only its own file can call it, or a later cell of a REPL session (see [sessions](docs/sessions.md)). That includes a function without parameters or a return type, whose return type is inferred. Another file can call such a function only once its signature names every type; for a function without parameters, a return type is enough, such as `-> void`. A function in another file can't share its name. Functions in the same file can share a name if you write the parameter types of each one. The compiler doesn't infer their return types, so they return nothing, and one whose body produces a value is an error until you write its return type. To keep two files' helpers of the same name apart, give each file a whole-file namespace of its own, such as `namespace Tools`. The file can still contain top-level statements and functions whose signatures are inferred. A top-level `let` is a global in the same way, and only its own file can read or assign it. Anything in its own file can call such a function, including a class, a trait, an operator or a generic function. A function called with arguments of more than one type takes their join, such as `int[]` for an `ARRAY[int]` and an `int[]`. A function can only read a top-level `let` written above it, and a top-level statement can't call a function that reads a top-level `let` declared below that statement, directly or through the functions it calls. Like a function literal, you can mark such a function `memo` or `pure`: `fib(n) memo => ...`. A function whose signature is inferred and that awaits returns `Concurrency.Future` when it doesn't return a value; if one returns a value after awaiting, you must write its return type, such as `-> Concurrency.Future[int]`.

A `use` statement brings names into scope, so code can refer to them without qualification. A `use` of a namespace imports every public symbol in it. A `use` of a single symbol imports that symbol:

```ghul
use IO.Std.write_line;            // a single static method
use IO;                           // every public symbol in the namespace
use Console = IO.Std;             // import under a different name
```

A `use` applies only within the namespace block that contains it. If a namespace is split across several blocks or files, each block needs its own `use` statements.

A qualified `use` names its target inside its qualifier: in `use IO.Std.write_line`, `write_line` is a member of `IO.Std`. The qualifier itself is relative, like any name - inside `namespace A.B.C`, `use B.E` means `A.B.E`. A target that is not a member of its qualifier but resolves through an enclosing namespace is accepted with a `use-outside-qualifier` warning; you can silence the warning by naming the namespace that declares the symbol.

One namespace doesn't need a `use`: `Ghul.Intrinsics`. It holds the names the language supplies: the built-in types such as `int` and `string`, the function and tuple types, and the operators on them. Every namespace block can use the names in `Ghul.Intrinsics` as if the block started with `use Ghul.Intrinsics;`. The runtime declares everything else in `Ghul` and its nested namespaces, and you import these like any other library: `use Ghul.Functional;` imports the functional combinators such as `apply` (runtimes before 35.0.0 declare them in `Ghul` itself), and `use Ghul.Pipes;` imports the pipe combinators. `use default` imports both. Your own definition can have the same name as one of these, such as your own `apply`. A file that doesn't import that name can use only your definition. A file that also imports the name can use both: your function and the imported function form one overload group, and the compiler resolves each call against both. The same holds for functions of one name imported from several namespaces: every global function in scope under a name is in one overload group, however it is brought into scope, and the group holds each function once however many ways it is reached. The compiler looks a function's name up in the calling namespace's own declarations first, then in the functions it imports by name with `use X.f`, then in the namespaces it imports whole with `use X`, then in the enclosing namespaces; among imports of the same kind, the earlier `use` line comes first. A function the calling namespace declares shadows an imported one that takes the same arguments, so your own `digits(n: int)` is called in place of the one `use Ghul.Pipes` imports. If two imported functions take the same arguments, a call that fits either one is an `ambiguous-call` error.

A name that is not a function follows the same order, and means the first declaration found: the calling namespace's own, then one a `use` imports by name, such as `use A.Box`, then one in a namespace it imports whole. When two namespaces it imports whole both declare the name, and the two are not both functions, a bare use of the name is ambiguous: the compiler reports an `ambiguous-import` warning that names both, and the name means the one the earlier `use` imports. To choose one, write the qualified name, `A.Box`, or a `use A.Box`. The namespaces `use default` imports are a tier below every explicit `use`, so a name an explicit import finds is never ambiguous with the default set's, but two namespaces of the default set that both declare a name are ambiguous with each other.

A `use` with a type expression on the right defines a *type alias*. A type alias names a type; it does not import a symbol:

```ghul
use IndexedString = (index: int, value: string);
use Handler = (int) -> void;
use Names = string[];
use MaybeName = string?;
use Numbers = Collections.LIST[int];
```

`use default` imports a fixed set of names that most files want. By default the set is `IO.Std.write_line`, `IO.Std.read_line`, `Ghul.parse`, `Ghul.Pipes`, `Collections`, `Ghul.Math`, `Ghul.NumberTheory`, `Ghul.Functional` and `Concurrency.run`, plus `dbl` and `sgl` as aliases for `double` and `single`. To replace the set, pass `--default-use` with one name per comma-separated entry. An entry can be `alias=name`, which imports the name under a different name: `dbl=double` imports `double` as `dbl`. The alias stands in the same default tier as a plain name, so an explicit `use` of the alias wins the same way. A name in the default set that the runtime doesn't define is skipped. The set is a fallback: a name that an explicit `use` in the same block imports, before or after the `use default`, means what that import says, and the default set's import of it is not a duplicate. A function the default set imports is another overload of its name. If an explicit import or the program's own declaration takes the same parameters, that import or declaration wins. In every other way `use default` is an ordinary `use`: it applies to the namespace block that contains it. Unless you ask for an implicit import with `--implicit-default-use`, a file that does not write `use default` doesn't get any of these names.

```ghul
use default

entry() is
    let totals = LIST[int]([1, 2, 3, 4])

    write_line("{totals |> filter(x => x % 2 == 0) |> reduce(0, (a, b) => a + b)}")
si
```

*More detail on this section: [language details](docs/details.md#namespaces-and-use), [sessions and submissions](docs/sessions.md#namespaces-and-use).*

## comments

`//` starts a comment that ends at the end of the line. `/*` ... `*/` encloses a comment that can span several lines. The compiler treats either kind of comment as whitespace.

A **doc comment** is a line comment that starts with exactly three slashes, `///`, as the first thing on its line. A block of doc comments directly above a declaration documents that declaration. An editor shows the text in hover and completion wherever code uses the declaration, including code in another assembly:

```ghul
/// Joins `parts` with `separator` between each pair.
///
/// - parts: the strings to join, in order
/// - separator: placed between adjacent parts, not at either end
join(parts: string[], separator: string) -> string => string.join(separator, parts)
```

*More detail on this section: [language details](docs/details.md#comments).*

## statement terminators

If you write one statement on each line, you need a `;` only to put two statements on one line.

A `;` separates two statements, or two simple declarations, on one line. A `;` at the end of a line is not needed. If the grammar accepts a `;` and the next token starts a new line, the compiler infers the boundary. The end of the file also ends a line, so the last construct in a file doesn't need a terminator. A construct that is incomplete at the end of a line continues on the next line. Examples are `a +`, and an argument list that doesn't have its `)` yet.

These rules decide where a line break ends a statement. The most common come first:

- A line that starts with `.`, `?`, `|>`, `&|>`, `||>` or `ref` continues the construct on the line above. So member chains, optional chains and thread-first chains can wrap.
- A line that starts with `(`, `[`, `` `[ `` or an operator starts a new statement. Examples are a destructure assignment `(a, b) = …`, an array literal, and a prefix `!`. Such a line is never joined to the line above as a call, an index or an infix operand. To wrap an operator expression, put the operator at the end of the line: write `a +` and then the newline. Do not write the newline and then `+ a`.
- Two string literals on adjacent lines join into one literal. If one statement ends with a string literal and the next statement starts with one, write a `;` between them. This is the one boundary that needs a written `;` (see [types and literals](#types-and-literals)).
- A bare `return` at the end of a line is a void return when the next line starts with a closing keyword (`fi`, `si`, `od`, …). Otherwise the `return` takes the next line's expression as its value. A statement after a `return` in the same block is unreachable, so the two readings do not conflict.
- In a parenthesised group, a top-level `,` makes the group a tuple, and an inferred boundary makes the group a block, exactly as a written `;` does. A compound statement at the end of a line is complete. The boundary falls after it, whatever starts the next line, and an operator at the start of the next line begins a new statement. To continue the expression, put the operator on the same line: `(if c then 2 else 5 fi - 1)` is 1 when `c` is true. If `- 1` is on its own line instead, it is a second statement and is the group's value.
- A postfix marker must be on the same line as the thing it marks. A modifier at the start of a line (`pure`, `static`, …) belongs to the next definition, not to the header above it. A `rec` at the start of a line is the recursive self-reference call, not the marker for a recursive function literal, and a function literal's `memo` and `pure` markers are on the line they follow.
- An `else` at the start of the line after a bare `assert` belongs to the assert, as its message clause, when the `else` is indented at least as far as the `assert`. Otherwise the `else` belongs to the enclosing `if` or `case` arm. Only indentation decides this. When the assert is on the same line as the `if` (`if c then assert x` / `else y fi`), an `else` at the same indentation as the `if` belongs to the assert. A `;` after the assert gives the `else` to the `if`.

*More detail on this section: [language details](docs/details.md#statement-terminators).*

## variables

See <https://ghul.dev/definitions.html#variables>.

`let` declares a local variable. The declaration has an inferred or explicit type and an initializer:

```ghul
let i = 1234;          // type inferred as int
let k: int = 5678;     // explicit type
```

A bare `let` declares an immutable local. It requires an initializer, its value is fixed, and assigning to it is an error. A local declared with a trailing `mut` can be reassigned. A `mut` local can omit its initializer. Such a deferred-init local starts with the default value of its type: zero, `false` or `null`.

```ghul
let counter mut = 0;     // initialised, will be reassigned
counter = counter + 1;

let result: int mut;     // deferred — default-initialised to 0
result = compute();
```

Definite-assignment analysis covers a deferred-init local. If you read it on a path that has not assigned it, the compiler reports a `definite-assignment` warning. Do not rely on the default value.

`null` does not decide a local's type. An initializer of `null`, or an assignment of `null`, means that the local can be absent. It doesn't tell the compiler the type of the value when it is present. The compiler takes the type from the other values assigned to the local, or from the fallback of a later `??`. The local's type is the optional of that type:

```ghul
let root mut = null;       // NODE?, from the assignment below
root = NODE("first");

let unknown = null;        // bool?, from the fallback
if unknown ?? false then
    ...
fi
```

When the initializer, the assignments and the uses of a local don't give it a type, the compiler reports `cannot infer type here` at the declaration. The local then needs a type annotation.

A `mut` local with an initializer but without a written type gets the join of the types of its initializer and of every value assigned to it later. So if the initializer is one union variant or one subclass, the local can still be assigned a sibling variant or subclass:

```ghul
let tree mut = Tree.EMPTY;     // Tree, from the assignment below
tree = Tree.NODE(tree, 1, Tree.EMPTY);

let pet mut = CAT();           // Animal
pet = DOG();

let xs mut = LIST([1, 2]);     // int[], the list trait both implement
xs = [3, 4];
```

In these cases the local keeps the type of its initializer, and the compiler reports the assignment:

- the join is `object` or `System.ValueType`
- the initializer or an assigned value is a value type

So `let i mut = 0; i = 1L` is an error, and so is assigning a value of an unrelated class. A written type (`let pet: Animal mut = CAT()`) always fixes this.

In a declaration or pattern position, `_` is the discard placeholder. These positions are `let _ = expr`, a destructure leaf `(_, b)`, a `for _`, an `if let _`, a discard parameter of a function literal, `_ => ...` or `(_, y) => ...`, and a typed discard `(_: T)`. The discard placeholder is different from the default-value expression `_` (see [language details](docs/details.md#variables)). The two appear in different syntactic positions, so they never conflict. `_[T]` is not valid as a function literal parameter, because a function literal parameter takes its type from `_: T`. Writing `_[T]` where a function literal parameter is expected is a compile error.

A single `let` can declare several variables, with inferred and explicit types mixed:

```ghul
let first = 1, second: int = 0, third = "three";
```

The discard placeholder `_` stands in for a variable name, and the value that would go into the variable is discarded. `let` declarations, tuple destructuring, function literal parameters and `for` loop variables accept `_`.

A variable is block-scoped: it is visible from its declaration to the end of the innermost enclosing block. `let` is only valid inside a function, method or property body.

A variable declared at namespace scope is a **global variable**. A global variable is a name and a type, without `let`. It cannot have an initializer:

```ghul
counter: int;            // a global variable
```

*More detail on this section: [language details](docs/details.md#variables).*

## types and literals

See <https://ghul.dev/language-basics.html>.

ghūl gives the .NET primitive types lowercase names:

- integers: `byte`, `ubyte`, `short`, `ushort`, `int`, `uint`, `long`, `ulong`, `word`, `uword`
- floating point: `single`, `double` and `decimal`
- `bigint`, an integer without a fixed width
- `complex`, a complex number with `double` parts
- `bool`, `char`, `void`

`string` and `object` are reference types from the .NET base class library.

`byte` and `ubyte` are the opposite way round from .NET. `byte` is `System.SByte`, which is signed. `ubyte` is `System.Byte`, which is unsigned.

```ghul
let count = 12_345;            // int
let hex = 0x1234_ABCD;         // int, hexadecimal
let big = 1_000_000_000L;      // long
let b = 99b;                   // byte
let ratio = 123.456;           // double
let coarse = 123.456s;         // single
let price = 19.99m;            // decimal
let huge = 900719925474099n;   // bigint
let z = 3r + 4j;               // complex
let letter = 'c';              // char
let greeting = "hello";        // string
```

You can group digits with `_`. An integer literal can have a radix prefix (`0x`) and a type suffix. The suffix has two optional parts, and both are case-insensitive. The first part selects the sign: `s` for signed or `u` for unsigned. The second part selects the size: `b` byte, `c` char, `s` short, `i` int, `l` long, `w` word. So `123b` is a `byte`, `0ub` is a `ubyte`, `4567s` is a `short`, `7890us` is a `ushort`, `222i` is an `int`, `0ul` is a `ulong` and `123w` is a `word`. The suffix `n` makes a `bigint`: `123n`. A numeric character literal (`65c`) cannot be unsigned. A `bigint` literal (`123un`) cannot be unsigned either, because .NET doesn't have an unsigned version of `System.Numerics.BigInteger`.

The compiler reads the digits first, for as long as they are digits of the literal's radix. So a letter that is a digit in the literal's radix is read as a digit. In hexadecimal this applies to `b` and `c`, which are both size selectors and hex digits. `0x20AC` is the `int` 8364 and `0xAB` is the `int` 171; neither has a suffix. To attach a suffix that would be read as a digit, put a backtick before it. The backtick marks the boundary and is not part of the value:

```ghul
let euro = 0x20AC`c;       // char, 8364
let byte_max = 0xFF`ub;    // ubyte, 255
let wide = 0x20ACl;        // long — `l` is not a hex digit, so no backtick
```

The backtick has the same meaning here as elsewhere: read what follows as itself, not with its default meaning. A decimal literal never needs it, because no size selector is a decimal digit.

`bigint` is a built-in name for `System.Numerics.BigInteger`, in the same way that `decimal` is a name for `System.Decimal`. `bigint` is the only name for it. It is a name, not a built-in type: its arithmetic operators and its ordering come from its own static operators and its `IComparable`. The language doesn't supply any of them. So a `bigint` doesn't have a width to overflow, and a `bigint` literal can't be out of range.

```ghul
let factorial mut = 1n;

for i in 1::30 do
    factorial = factorial * bigint(i);
od

write_line("{factorial}");     // 265252859812191058636308480000000
```

An `int` or `long` operand widens to `bigint` in arithmetic, `%` included, and in ordering, so if `total` is a `bigint`, `total * 2` and `total < 100` are valid. You can't mix any other operand with a `bigint`: a `single`, `double` or `decimal` operand is an error, and the bitwise operators never widen. Equality doesn't widen either, so `total == 2` is an error; write `total == 2n`. `==` and `!=` on two `bigint`s compare their values, as they do on two `decimal`s, so `factorial(25) == factorial(24) * 25n` is true. `=~` gives the same answer.

A fractional literal is a `double` unless it has a suffix: `s` for single, `d` for double, `m` for decimal, in either case. The `m` suffix also works on a literal with only digits, to write an integral decimal (`100m`). Exponent notation is valid, with an optional sign: `1.5e3`, `1.5E-3`, `1.5E+308`.

`complex` is a built-in name for `System.Numerics.Complex`, as `bigint` is for `BigInteger`, and `complex` is the only name for it. The suffixes `r` and `j`, in either case, make a `complex` literal from decimal digits: `2.5r` is the complex number with real part 2.5 and imaginary part zero, and `2.5j` the one with real part zero and imaginary part 2.5. Both suffixes also work on a literal with only digits (`2r`, `3j`) and with an exponent (`1.5e3j`). A complex number with both parts is the sum of the two, `3r + 4j`, or `complex(3.0, 4.0)`.

A `complex`'s arithmetic operators take two `complex` operands, and an `int`, `long`, `single` or `double` operand widens to `complex`, as an `int` widens to `double`: `z * 2` and `1.5 + z` are `complex`. .NET's own mixed `complex` and `double` operators are not imported. You can also construct a `complex` from one `double`, `single`, `int` or `long` as its real part, as in `complex(x)`. Equality doesn't widen: `z == 2.0` is an error.

```ghul
let z = 3r + 4j;

write_line("{z * z} {z.magnitude} {complex.sqrt(-4r)}");   // <-7; 24> 5 <0; 2>
```

ghūl widens a number implicitly, never narrows it. `int` widens to `long`, `single` and `double`; `long` to `single` and `double`; `single` to `double`; and each of the four to `complex`; `int` and `long` also widen to `bigint`. A widening happens in these places, and nowhere else:

- **An arithmetic or ordering operator** whose operands are two of these types widens the narrower operand and works in the wider type. So `3 * 0.5` is `1.5`, an `int` times a `long` is a `long`, and `n < 2.5` compares as `double`. If two result types are possible, the narrower wins: `long * single` and `int * single` are `single`. `%` widens between `int` and `long`, and from either to `bigint`; shifts and the bitwise operators never widen. An operator over the exact operand types is always chosen over a widened one.
- **A call argument** widens to the parameter's type, for a function, a method or a constructor: `sqrt(n)` with `n: int` calls `sqrt(double)`, and `values.add(n)` adds to a `LIST[double]`. An overload that takes the argument as it is wins over one the argument only reaches by widening, so with `f(int)` and `f(double)`, `f(n)` calls `f(int)`; among widened overloads the narrowest wins, so with `g(long)` and `g(double)`, `g(n)` calls `g(long)`. An `object` or type-parameter parameter takes the value as it is, unwidened.
- **A typed slot**: a value stored in a local, field, property or indexer of a wider type, by a `let` with a type or by assignment, and a value that a function declared to return a wider type returns, by `return`, as its `=>` body or as the last statement of its body. So `let d: double = n`, `total = n` with `total: double`, `values[0] = n` with `values: LIST[double]`, and `return n` or a final `n` in a `-> double` function widen. A slot or parameter of the optional of a wider type, such as `double?`, takes the widened value too.
- **A join**: the arms of an `if` or `case` expression, and the elements of an array literal, join to the widest of their types when each is one of these types or widens to it. `if c then 1 else 2.5 fi` is a `double`, and `[1, 2.5, 3L]` an array of `double`. If the expression has an expected type, each arm or element widens to that type instead. A `null` arm or element makes the joined type optional: `if c then null else 5 fi` is an `int?`, and `[null, 5]` is an array of `int?`.

A widening never reaches through a type argument: a `LIST[int]` is not a `LIST[double]`, and a tuple `(int, string)` doesn't widen to `(double, string)`, so the elements of a tuple don't widen in a join.

Equality doesn't widen. Ordering compares magnitudes, so it widens; `==` compares representation, so its operand types must already match. `i == d` and `i =~ d` with `i: int` and `d: double` are errors: convert one explicitly, as in `double(i) == d`, for value equality. Any other mix, such as `decimal` with `double`, or an assignment of a `double` to an `int`, also needs a `cast`.

Upcasting is implicit: you can assign a value to a variable of any ancestor type. So you can assign a `string` to an `object` without a cast.

```ghul
let a = 1.0 + 1;                 // ok, the int widens to double
let h: double = 1;               // ok, the int widens to double
let b = 1.0m + cast decimal(1);  // decimal never widens: explicit cast
let o: object = "hello";         // ok, string is an object
```

Each scalar type is also a constructor that takes any other scalar. The constructor converts exactly as a cast to that type does. `double(n)` is `cast double(n)`. `int(x)` truncates, as `cast int(x)` does. A value out of range wraps, as it does with a cast. `_(n)` converts to the scalar type that the context expects. The argument must be a scalar: `int("42")` does not parse a string. Convert a value held as `object` or as a type parameter with `cast`, which unboxes it.

`pow` raises a number to a power. `pow(x, y)` on two `double`s calls the platform's power function. Every integer type and `bigint` also has a `pow` that takes an `int` exponent and returns the base's type: `pow(2, 10)` is 1024, and `pow(3L, 30)` is a `long`. An integer `pow` whose result does not fit its type throws `OverflowException`, where `*` wraps, and a negative exponent throws `ArgumentOutOfRangeException`. Because `pow` has several overloads, a call whose arguments are all untyped casts, such as `pow(cast(x), cast(y))`, doesn't resolve, because the compiler can't tell which type to cast to. Name the type, as in `pow(double(x), double(y))`. `pow` is in `Ghul.Math`, so `use default` imports it.

```ghul
let n = 7;
let half = double(n) / 2.0;      // 3.5
let code = int('A');             // 65
let total: long = _(n);          // 7
```

You can omit a cast's target type when the surrounding expression determines it. `cast(v)` converts `v` to the type that its position requires. These positions are a typed `let` initializer, an assignment, a `return` or `=>` body, an argument, the other parameter of an operator, an index, and the callee of a call:

```ghul
let total = cast(count) + average;   // count converts to double
let d: double = cast(i);             // to double
takes_a_double(cast(i));             // to double
values[cast(index)];                 // to whatever the indexer takes
```

A **string literal** can interpolate expressions. `{` starts an expression and `}` ends it. The expression's value is converted to a string at that point in the literal. `string` doesn't have a `+` operator, so use interpolation to join strings:

```ghul
let greeting = "hello {name}, you are {age} years old";
let combined = "{prefix}{suffix}";                  // concatenation
```

An interpolated expression can have an alignment and a format specifier, as in .NET: `{expr, alignment : format}`.

A format applies to a number, and to a value whose type implements `Ghul.Formattable`. The value is written with its `to_string(format, format_provider)`, without a provider. A format on any other value is ignored, as on .NET. To make a type of your own accept a format, implement `Ghul.Formattable`.

```ghul
let padded = "[{value,12:F3}]";     // [    1500.000]
```

The static type of an interpolated value decides how it is written:

- A string, a number, an enum, and any type that declares its own `to_string` are written with that `to_string`.
- A `bool` is written `true` or `false`, the ghūl spelling.
- An optional is written as the value it holds, by these same rules, or as `null` when it doesn't hold a value.
- A function value is written on the native targets as the shape of its function type, such as `() -> int` or `int -> string`, without effect marks such as `pure`. On .NET it is written with its delegate's `ToString`, the delegate's type name.
- Every other value is written by the runtime's `$`. This covers an array, a list, a tuple, a struct or class that doesn't declare a `to_string`, a value held as `object`, a trait and a type parameter. `$` writes a sequence as its elements in brackets, a tuple as its elements in parentheses, and a record as its type and members. Without `$`, these values would be written as their .NET type name.
- A type from an assembly that the ghūl compiler did not compile, and that doesn't declare a `to_string`, is written with its .NET `ToString`, usually its type name: writing it by its members would run whatever its property getters do. A ghūl type from another assembly follows the rules above, as it would in source.

An alignment pads the text that these rules produce, and a format applies to every number or `Ghul.Formattable` value that these rules write, including the value an optional holds. So `{xs,-12}` pads `[1, 2, 3]`, `{flag,6}` pads `true`, and an absent `{opt:F2}` is `null`.

```ghul
struct POINT(x: int public, y: int public);

let xs = [1, 2, 3];
let found: string? = null;

"{xs} {(1, "one")} {POINT(3, 4)} {true} {found}"
                                     // [1, 2, 3] (1, one) POINT(x = 3, y = 4) true null
```

Adjacent string literals join into one literal, so you can split a long string across lines. You can mix plain and interpolated literals. A comment counts as whitespace, so a literal followed by a comment still joins the next literal. Only a `;` separates two adjacent literals. This `;` is the one statement terminator that has an effect: when one statement ends with a string literal and the next statement starts with one, the `;` keeps the two literals apart. The `redundant-semicolon` warning never reports this `;`:

```ghul
let band = "top";
"{band} band"        // a new statement — without the `;` the two
                     // literals chain, and band is not defined yet
```

The text inside the braces is an *expression*. So you write a string literal inside the braces normally: `"{format("hello")}"` doesn't need escapes for its inner quotes. To write a literal brace, double it: `"{{"` and `"}}"`. The escapes are `\t`, `\n`, `\r`, `\\`, and `\u` followed by exactly four hex digits for any character code. So the euro sign is `"\u20AC"` and the escape character is `"\u001B"`. Four hex digits are one UTF-16 code unit, which is one `char`. Write a code point above `U+FFFF` as its surrogate pair: `"\uD83D\uDE00"` is one grinning face, and is two `char` values. The `\u` escape always takes exactly four digits, so it never takes the text after it: `"\u0041cat"` is `Acat`. Any other character after a `\` is that character, so `\"` is a quote. The compiler warns about a letter written that way (`"\b"` is `b`, not a backspace).

A **list** of `E` is written `E[]`. `E[]` is `Collections.List[E]`, the .NET `IReadOnlyList<E>`: anything with a `count` and a read-only indexer. The two spellings are the same type, so either is valid wherever the other is, and diagnostics, hover and inlays show `E[]`. An **array** type is written `ARRAY[E]`. An array is a list with a fixed size: it doesn't have an assigning indexer, its elements can't be passed by `ref`, and its length is its `count`. An array literal is a comma-separated list in square brackets. Its element type is the most specific type that every element is compatible with, or `object` if the elements don't have a closer common ancestor:

```ghul
let primes = [2, 3, 5, 7, 11];          // ARRAY[int]
let mixed = ["frog", 1234, 12.5];       // ARRAY[object]
let rows = [[1, 2], [2.5]];             // ARRAY[ARRAY[double]]: rows written as literals join too
let p = primes[2];                      // indexing, 0-based
let names: string[] = ["ada", "grace"]; // an array is a list
```

Write `E[]` wherever a value is only read: a parameter, a field, a return type. Write `ARRAY[E]` where the value must be an array: a .NET method that takes or returns one, a `typeof`, a `cast`.

The empty array literal `[]` is valid wherever the context gives the element type. These contexts are an explicitly typed `let`, a `return`, the parameter type of a call argument, a sibling element in an enclosing array literal, and the other arms of an `if` or `case` expression that the `[]` is an arm of. An untyped immutable local initialized with `[]` takes its element type from its later uses in the same body. Examples are passing the local where an array is expected, and putting it in an array literal that is passed where an array is expected. When no use gives the element type, the element type is `object`.

A non-empty array literal passed as an argument can be built at the type of its parameter. This happens when each element converts to the parameter's element type, but the literal built from its elements alone does not convert to the parameter type. Tuples are the common case, because tuples are value types and value types are invariant. For example, when `[("+", APPEND())]` is passed to a parameter of type `(name: string, operation: Operation[string]){}`, the compiler builds it as a sequence of `(name: string, operation: Operation[string])` pairs and converts each tuple as any tuple value converts. It is not built as a `(string, APPEND)[]`. For a generic parameter, the compiler matches the parameter after the call has bound its type arguments.

A sequence of `E` is anything a `for` loop can iterate. Its type is written `E{}`. `E{}` is `Collections.Iterable[E]`, the .NET `IEnumerable<E>`, in the same way that `E[]` is `Collections.List[E]`. The two spellings are the same type, so either is valid wherever the other is. Diagnostics, hover and inlays show `E{}`. The braces follow the element type in every type position, and combine with the other suffixes: `int{}?` is an optional sequence, `int[]{}` is a sequence of lists and `int{}{}` is a sequence of sequences. Put a tuple type or function type in parentheses first, as for `[]`:

```ghul
total(values: int{}) -> int => values |> sum()

let words: string{} = ["alpha", "beta"]
let pairs: (int, string){} = [(1, "one")]
```

An index that is a **range** takes a slice of the source. `..` and `::` count both endpoints from the start, as everywhere else. `..<` and `::<` count the end endpoint back from the end of the source. `..<<` and `::<<` count both endpoints back from the end. The number of `<` characters is the number of endpoints counted back from the end, starting with the end endpoint. `<0` is the length, so `a..<0` runs from `a` to the end:

```ghul
let xs = [10, 20, 30, 40, 50];

xs[1..3];        // 20, 30
xs[1..<1];       // 20, 30, 40   — up to one back from the end
xs[1..<0];       // 20, 30, 40, 50 — to the end
xs[3..<<0];      // 30, 40, 50   — the last three
```

The slice is an `E[]` that reads the source. The slice doesn't copy the source, so a later change to a mutable source is visible in the slice. Arrays, strings and any type that implements `Collections.List[E]` accept a range index. A range index on a string returns a string, which is a copy of the slice. A range index is read-only: you can't assign through a slice. A type can declare its own `[r: Ghul.IndexRange]` indexer, and the compiler uses that indexer first.

The from-the-end operators build a `Ghul.IndexRange`. A `Ghul.IndexRange` has endpoints that only have values relative to a length, so you can't iterate a `Ghul.IndexRange`. You can iterate `..` and `::`. `for i in 1..<1 do` is an error.

A **two-dimensional array** of `E` is written `E[,]`, and a three-dimensional one `E[,,]`. Each further comma adds a dimension, up to seven: `E[,,,,,,]`. More than seven is an error. `E[,]` is `Collections.Matrix2[E]`, a list of its rows, `E[,,]` is `Collections.Matrix3[E]`, a list of its planes, and `E[,,,]` to `E[,,,,,,]` are `Collections.Matrix4[E]` to `Collections.Matrix7[E]`, each a list of its parts along the first dimension. Diagnostics, hover and inlays show the bracket spelling. All of them are read-only and covariant:

- `m[i, j]` (or `c[p, i, j]`, with one index for each dimension) reads one element. `m[i]` is row `i` as an `E[]`, and at a higher rank it is part `i`, an array of one dimension fewer. Rows and parts are views, not copies.
- `count` is the number of rows (or planes, or parts), and iterating gives the rows (or planes, or parts).
- `lengths` is the extents as a tuple, `(rows, columns)` or `(planes, rows, columns)`, and above three dimensions a tuple of unnamed `int`s. `extents` is the same as a list, and `rank` is the number of dimensions.
- `elements` is every element, with the last index varying fastest: row by row.
- An index out of range throws, and above three dimensions the message names the dimension, numbered from 0.
- On an `E[,]`, `columns` is the list of its columns, and `transpose` is the `E[,]` with rows and columns swapped, so `m.transpose[j, i]` is `m[i, j]`. Both are read-only views, not copies, so they show later changes to a `MATRIX`; `ARRAY_2(m.transpose)` makes a copy.
- On an `E[,]`, `m.minor(i, j)` is the `E[,]` without row `i` and column `j`, also a read-only view.
- `=~` compares element by element, and is true only for equal extents.

A **matrix literal** writes an `E[,]` directly: inside one pair of brackets, `;` ends a row, so `[1, 2; 3, 4]` is a 2 by 2 `int[,]` without any annotation around it. The compiler joins its element type from its elements, as it does for a list literal, or takes it from an array of the same number of dimensions expected of it. You can also name the element type with `[...]: E`. The rows must all have the same length, and an empty row is an error. A `;` can end the last row, and a literal written over several lines usually puts one row on each.

A run of `;` between rows writes an array of more dimensions: `;;` ends a plane, so `[1, 2; 3, 4;; 5, 6; 7, 8]` is a 2 by 2 by 2 `int[,,]`. `;;;` ends a three-dimensional part, and so on up to seven dimensions; a run of seven `;` is an error. The longest run in the literal sets its number of dimensions, and `; ;` counts the same as `;;`. Every plane, and every part of more dimensions, must have the same shape as the first:

```ghul
let a = [1, 2; 3, 4]             // int[,]
let d: double[,] = [1, 2; 3, 4]
let rotation = [
    0, -1;
    1, 0
]
let cube = [                      // int[,,], 2 by 2 by 2
    1, 2;
    3, 4;;
    5, 6;
    7, 8
]
```

A `;` inside a paren block, an `if`, or a function literal's `is ... si` body belongs to it, not to the matrix, so `[(let q = 1; q + 1), 2; 3, 4]` is 2 by 2. A function literal written with `=>` ends at the `;`, so `[(x: int) => x + 1; (x: int) => x]` is a column of two functions. A matrix literal can't be a `when` value.

A nested array literal of rows also builds an `E[,]` where one is expected: from an annotation, a return type or a parameter. A literal of planes builds an `E[,,]` in the same way, and a literal nested deeper builds an array of up to seven dimensions. Rows written as literals must all have the same length, and planes the same shape, and if they don't, the literal is an error. If an `E[,]` isn't expected, a literal is an array of arrays, as before:

```ghul
let m: int[,] = [[1, 2, 3], [4, 5, 6]]
let c: string[,,] = [[["a", "b"]], [["c", "d"]]]

m[1, 2]          // 6
m.lengths        // (2, 3)
m[1]             // [4, 5, 6]
m.columns[2]     // [3, 6]
m.transpose      // [[1, 4], [2, 5], [3, 6]]
```

`MATRIX(...)` builds a mutable two- or three-dimensional array, which `m[i, j] = v` assigns to. It takes the rows or planes to copy, or a source and the extents to fill row by row from it, reading only as many elements as it needs: `MATRIX([[1, 2], [3, 4]])`, `MATRIX([[[1, 2]], [[3, 4]]])`, `repeat('.') |> MATRIX(5, 4)` and `from(1) |> MATRIX(2, 3, 4)`. `MATRIX` throws if the rows of a rows or planes argument aren't all one length, or if a source has too few elements. The read-only `Collections.ARRAY_2` and `Collections.ARRAY_3` that literals build take the same arguments: `ARRAY_2(rows)`, `ARRAY_2(source, r, c)`, `ARRAY_3(planes)` and `ARRAY_3(source, p, r, c)`, with the pipe form `repeat(0) |> ARRAY_2(3, 3)`. Each also takes a function of the indices in place of a source: `((r, c) => r * c) |> ARRAY_2(9, 9)` and `((p, r, c) => p + r + c) |> MATRIX(2, 3, 4)`. Arrays of four to seven dimensions are built in the same way, from a source or from a function of their indices: `repeat(0) |> MATRIX(5, 4, 3, 2)` and `((a, b, c, d) => a + d) |> ARRAY_4(5, 4, 3, 2)`. `ARRAY_4` to `ARRAY_7` also copy nested lists, `ARRAY_4(parts)`, and so does `MATRIX_4(parts)` to `MATRIX_7(parts)`. On a two-dimensional `MATRIX`, `m[i] = row` replaces row `i`, which must have one element for each column, and `m.swap_rows(i, j)` exchanges two rows. A .NET multidimensional array is a different type, and you can't use it from ghūl (see [.NET interop](#net-interop)).

`VECTOR(...)` builds a `Collections.VECTOR[E]`, a mutable list of fixed length that `v[i] = x` assigns to. It takes a sequence to copy, or a source and a length to read that many elements from: `VECTOR([1, 2, 3])` and `repeat(false) |> VECTOR(100)`. `VECTOR` throws if the length is negative or the source has too few elements. It is an `E[]`, so it reads, counts and iterates like any list, and `Ghul.LinearAlgebra` takes it as a vector. Use it only if you assign to a fixed-length table by index, and use a `LIST` otherwise.

**Linear algebra** is in `Ghul.LinearAlgebra`, which `use default` doesn't import. With `use Ghul.LinearAlgebra`, an `E[]` is a vector and an `E[,]` a matrix, for any numeric `E`. The operators are:

- `+`, `-`, `⊙` (the element-wise product) and `/` (element by element) between two vectors or two matrices of the same shape, and unary `-`.
- `+` and `-` between a matrix and a scalar of the element type, with the scalar on either side, apply to each element.
- `*` and `/` by a scalar of the element type, with the scalar on either side of `*`; `/` divides as the element type does, so an integer matrix's elements are truncated.
- `*` between two matrices is the matrix product, and between a matrix and a vector treats the vector as a column (`m * v`) or a row (`v * m`).
- `⋅` is the dot product of two vectors. `⊗` is the outer product of two vectors, and the Kronecker product of two matrices.
- `×` is the cross product of two vectors of three elements.
- Each product also has a name, for code typed without the symbols and for pipes: `dot(a, b)`, `cross(a, b)`, `outer(a, b)`, `kronecker(m, n)` and `hadamard(a, b)` (vectors or matrices), so `u |> dot(v)` is `u ⋅ v`. Each compiles to the same code as its symbol.
- `m ** n` raises a square matrix to an `int` power, and `m ** 0` is the identity. `hadamard_power(a, n)` raises each element of a vector or matrix to a non-negative `int` power instead.

`identity[E](n)` is the `n` by `n` identity, and takes its element type from the context if there is one: `let i: double[,] = identity(3)`. `norm(v)` is the length of a `double` or `single` vector. `trace(m)` and `determinant(m)` work for any numeric element type; `determinant` is exact for the integer types. `inverse(m)`, `solve(m, v)` and `solve(m, b)` (with a right-hand side to each column of `b`) work over `double` and `single`, and on .NET over `decimal` and `complex` too. Each result is a new array or two-dimensional array. These functions throw `ArgumentException` with both shapes in the message if the operands' shapes don't fit, if a matrix isn't square where a square one is needed, or if a matrix is singular. The order in which a dot product or a matrix product sums its terms isn't specified, so a floating-point result can differ in its last places between targets.

```ghul
use Ghul.LinearAlgebra

let a: int[,] = [[1, 2], [3, 4]]

a * a            // [[7, 10], [15, 22]]
a * [1, 1]       // [3, 7]
a.transpose * a  // [[10, 14], [14, 20]]
a ** 3           // [[37, 54], [81, 118]]
determinant(a)   // -2
[1, 2, 3] ⋅ [4, 5, 6]   // 32

let s: double[,] = [[2.0, 1.0], [1.0, 3.0]]
solve(s, [3.0, 5.0])    // [0.8, 1.4]
```

A **tuple** groups two or more values, which can have different types. A tuple with one element is an error. A tuple has at most 7 elements. Tuple types and tuple literals both use parentheses. Elements can have names. An unnamed element has the name of a backtick and its index. Tuples are immutable and can nest, and you can destructure them. Tuples compare element by element with `=~`. `==` on a tuple is an error, as on any other struct (see [equality](#equality)):

```ghul
let pair = (10, "hello");                  // (int, string)
let point = (x = 10, y = 20);              // (x: int, y: int)
let x = point.x;
let first = pair.`0;                       // positional access
let (name, age) = ("alice", 30);           // destructuring
```

You can assign a tuple to a tuple type when each element of the target type accepts the corresponding element. So a `(CAT, Shape.DOT)` value is valid where an `(Animal, Shape)` is expected, and an `(int, string)` is valid where an `(int, object)` is expected. The .NET tuple type is invariant, so the compiler rebuilds the value at the wider type at the point of conversion. It converts each element as that element converts on its own, including boxing and widening to optional. This rule applies to tuple values only. It does not make function types that return tuples assignable: a `(int) -> (int, int)` value is not a `(int) -> (object, object)`.

An unnamed element of a tuple literal that is a bare identifier takes its name from the identifier. So `(a, b)` constructs the same tuple as `(a = a, b = b)`. When the identifier is a field whose name starts with one underscore (a private member), the compiler removes the leading `_` from the element name. So `(_count, _total)` made from private fields has the type `(count: ..., total: ...)`. Locals keep their names unchanged. The compiler removes only one leading underscore.

Destructuring has two forms, **positional** and **by-name**. The syntax shows which form is used.

Every type in a pattern is optional, at every depth and in every position, for a single name as much as for a pattern. Write one only to give a name an explicit type, or to test a value's type in a refutable pattern (`if let`, `while let`, a `case` arm). Otherwise the type comes from the value. The one exception is a signature that must be typed: every name in a parameter pattern of a method or a namespace-scope function needs a type, from the pattern's type or from its own.

Wherever a tuple pattern can take a type on its right, it can take the same type spread across its elements. These three are the same pattern:

```ghul
((a, b), (c, d)): ((DOG, CAT), (CAT, DOG))
((a, b): (DOG, CAT), (c, d): (CAT, DOG))
((a: DOG, b: CAT), (c: CAT, d: DOG))
```

A tuple-typed group takes its types on the group or inside it, not both: `(a: int, b): (int, int)` is an error. A group typed as a variant or as a type with a `deconstruct`, such as `(value, left, right): Tree.NODE`, doesn't give the types of its parts, so the elements inside it can have types of their own.

What a type means depends on where the pattern is:

- In `let` and `for`, the value is assigned to the type, as in `let x: T = e`: it must be assignable to `T`, or a number that widens into it. `let (total: long, count) = (3, 4)` makes `total` a `long`, and `let (name: string, age) = (3, 4)` is an error.
- In `if let`, `while let` and a `case` arm, the type is a test: the pattern matches only when the value at that position has the type. A tuple type is tested element by element, so `((a, b), (c, d)): ((DOG, CAT), (CAT, DOG))` over a `((ANIMAL, ANIMAL), (ANIMAL, ANIMAL))` tests each of the four values. A value whose own type already has the written type is not tested.
- In a parameter, the types give the parameter its type (see [functions](#functions)).

A **positional** target list `(a, b, ...)` matches the source by the first of these that applies:

1. a value tuple with the same number of elements
2. a `deconstruct(...)` instance method whose parameters are all `T ref`
3. the positional members `` `0 ``, `` `1 ``, ...

The `deconstruct` method covers .NET types such as `Collections.KeyValuePair[K, V]`, ghūl classes that write each `T ref` parameter with postfix `!`, and classes with a primary constructor, for which the compiler synthesises a `deconstruct` (see [primary constructors](#primary-constructors)). You can't destructure a type positionally if it doesn't have any of these. Use the by-name form for it.

```ghul
for (key, value) in dict do          // KeyValuePair.deconstruct
    write_line("{key}={value}");
od

class POINT is
    x: int; y: int;
    init(x: int, y: int) is self.x = x; self.y = y; si
    deconstruct(a: int ref, b: int ref) is
        a! = x;
        b! = y;
    si
si

let (px, py) = POINT(3, 7);
```

A **by-name** target list `(local = field, ...)` takes each element from the named member of the source. `local` is the new local variable, and `field` is the name of the member. `(x = x, y = y) = point` assigns field `x` to local `x` and field `y` to local `y`. `(new_x = x, new_y = y) = point` gives the locals new names. Each `(...)` group is either all positional or all by-name. Mixing the two forms in one group is a parse error. Each nested group can take its own form:

```ghul
let (a, (bb = b, cc = d), d) = triple;   // outer positional, middle by-name
```

In a refutable context (`if let`, or a `case` `when` pattern), a literal on the left of `=` is a test for equality, not a new variable. `("Alice" = name, a = age)` matches when `source.name` is equal to `"Alice"`, and assigns `source.age` to `a`. The rule is the same everywhere: the left of `=` is what to do with the value (assign it to a new local, or compare it with a literal), and the right of `=` names the member to read.

Postfix `!` on a `T ref` or a `T ptr` dereferences it: `p!` reads the value, and `p! = v` writes the value. On a `T?`, postfix `!` asserts that the value is present and returns the value (see [optional types](#optional-types)). The parser produces the same node for both, and the compiler uses the operand type to choose the meaning. Outside a `deconstruct` body, you rarely need the dereference form: ghūl code usually takes a `ref` only to pass it to a .NET method that follows the try pattern.

On the .NET target, you can't call a function value that has a `ref` parameter, because the .NET function types don't take references. This includes a nested function and a function literal. The compiler reports an error at the call. Use a method or a global function instead, or return the value.

A `ref` refers to a local or a field. A `ref` to an element read through an indexer, such as `xs[i] ref` or `m[i, j] ref`, is an error, whatever the collection: an indexer gives a copy, and an array's elements are read-only.

*More detail on this section: [language details](docs/details.md#types-and-literals).*

## functions

See <https://ghul.dev/definitions.html#functions>.

A function definition is a name, a parenthesised argument list, an optional return type after `->`, and a body. The body is either one expression after `=>`, or a block between `is` and `si`:

```ghul
add(a: int, b: int) -> int => a + b;

multiply(a: int, b: int) -> int is
    let result = a * b;
    return result;
si
```

A method's signature is fully explicit, and so is a named function's in a file with a namespace block. Every argument has a written type. The return type is written after `->`; a function without `->` returns `void`. In a file without a namespace declaration, or with a whole-file namespace, the compiler infers any types that a function leaves out of its signature (see [namespaces and `use`](#namespaces-and-use)).

You can declare a global function, a static method, a struct method or a constructor without a body, such as `total(xs: int[]) -> int;`. Such a function is a placeholder: calling it throws `Ghul.NotImplementedException`, with the function's name as the message. A class method without a body is [abstract](#classes) instead. A function marked `@extern` is [a call into foreign code](docs/targets.md#foreign-functions).

A block body returns its value with an explicit `return`, or by ending with an expression. In a non-void body, the final statement is the function's return value on the fall-through path when its type is assignable to the declared return type. This holds with or without a `;` after the statement. An expression, an `if` or `case` expression, and a parenthesised block can each be this final value, the *tail*.

- A tail with a non-void type that is not assignable to the return type is an error at the tail: a non-void body ends in a value of its return type, or in an explicit `return`. A statement before the end is evaluated and its value dropped.
- A void tail is a statement. Examples are a call with only side effects, and an `if` or `case` whose arms all diverge or only have side effects. The body falls off the end and returns the default value of the return type, and the compiler gives a `definite-return` warning.
- An asynchronous function accepts a bare `T` value as its tail wherever it accepts `return T`.
- Loops, `let`, assignments and `assert` never provide a tail value. Labelled statements and `try` blocks do not provide one either, until `try` has an expression form.
- A void body accepts any tail and discards it. This holds at the end of a void method and in an expression body. So `f(x: int) -> void => g(x);` discards the result of `g`.
- None of these rules apply to a generator. When a generator falls off the end, its stream ends.

A function whose result depends on the values of its arguments can have a `case` over the arguments as its body, with one arm for each case. This is the same as a function defined by equations in Haskell or Elixir. With more than one argument, the scrutinee is a tuple of the arguments. The arms have the same exhaustiveness checking, narrowing and guards as any `case`:

```ghul
gcd(a: int, b: int) -> int =>
    case (a, b)
    when (_, 0) then a
    else gcd(b, a % b)
    esac
```

A function declared at namespace scope can be overloaded on its argument types. When several overloads fit a call equally well, the compiler compares their parameters position by position, and an overload wins if it is at least as specific at every position and more specific at one. Overloads that are each more specific at a different position stay ambiguous, and the call is an error.

- After type arguments are bound, a parameter is more specific than another it is assignable to: `string` is more specific than `object`, and a derived class is more specific than its base.
- If the bound parameters are the same type, the declared parameters decide. A parameter is more specific when substituting the other's type parameters gives it: `int` is more specific than `T`, `(int, int) -> T` than `T`, and `T[][][]` than `T[][]`.
- If the bound parameters are unrelated types, a generic parameter that takes the argument's type arguments unchanged is more specific than a fixed one that accepts them only converted. Otherwise the declared parameters decide, as above.
- When the parameters accept exactly the same values, an overload that doesn't have type parameters of its own is more specific than a generic one.

For a `string[]` argument, `f(items: List[string])` is chosen over `f[T](items: Iterable[T])`, and `f[T](items: Iterable[T])` is chosen over `f(items: List[object])` or `f(items: object)`. ghūl doesn't have default argument values.

A program starts at a function named `entry`. In a file without a namespace, the program can instead start at the top-level statements, which the compiler collects in source order into the entry point.

An `entry` function can declare any subset of two parameters. The compiler recognises each parameter by its declared type, not its name:

- a `string[]`, or an `ARRAY[string]`, holds the command-line arguments
- a `Ghul.Environment` gives access to the process environment. `Ghul.Environment` is a ghul-runtime trait that reads and writes the process's environment variables.

So `entry()`, `entry(args: string[])`, `entry(env: Ghul.Environment)` and `entry(args: string[], env: Ghul.Environment)` are all valid, with the parameters in either order. The compiler also recognises the environment parameter when its type is named through a `use`: `use Ghul;` then `entry(env: Environment)`, `use Ghul.Environment;` then `entry(env: Environment)`, or the alias `use X = Ghul.Environment;` then `entry(env: X)`. `entry` returns nothing, an `int` exit status, a `Concurrency.Future`, or a `Concurrency.Future[int]` whose `int` is the exit status. The compiler recognises the two `Future` types by name, as it recognises `Ghul.Environment`. It recognises them when they are written in full, or when they are named through a `use` of `Concurrency`, a `use` of `Concurrency.Future`, or an alias for it.

The real entry-point signature either doesn't take any parameters or takes one `ARRAY[string]`. When `entry` declares the environment parameter, declares its arguments as a `string[]`, or returns a `Concurrency.Future`, the compiler synthesises a private wrapper with that signature. The wrapper resolves `Ghul.Environment` and calls `entry`. For an `entry` that returns a `Concurrency.Future`, the wrapper runs the call to completion with `Concurrency.run`. Otherwise `entry` compiles directly to the program's real entry point.

This recognition applies only to a global function found by name: the default `entry`, or the name that `--entry` gives. It does not apply to a class's static method used as the entry point. Such a method takes an `ARRAY[string]`, or it doesn't take any parameters.

A function with the build's entry-point name and any other signature is an error at the function. The error names the part of the signature that is invalid:

- a return type that isn't `int`, `void`, or one of the two `Future` types above. The compiler reports this error for another task-like type, such as `System.Threading.Tasks.ValueTask`.
- a `Concurrency.Future[T]` whose `T` is not `int`
- more than one parameter
- a parameter of any other type

In this case the file's top-level statements do not run instead.

`--entry <name>` changes the entry-point name. An `@entry` pragma marks any function as the entry point, whatever its name. On a function not named `entry`, it also takes precedence over a file of top-level statements, which then compile but don't run.

A formal parameter can be a tuple-destructure pattern instead of a plain name. It is still one parameter, of the written tuple type. On entry, the pattern is unpacked into its named elements, in the same way as a `let (a, b) = pair;` local:

```ghul
add_pair((a, b): (int, int)) -> int => a + b;

add_pair((3, 4));    // 7
```

Patterns can nest, and can be mixed with ordinary parameters: `f(x: int, (a, b): (int, int), y: int)`. The pattern goes left of the `:` and the parameter's type on the right, as with any parameter: `(a, b): (int, int)` has the same shape as `a: int` or `ab: (int, int)`, and the element types come from that type. The types can be spread across the elements instead, as in any pattern: `add_pair((a: int, b: int))` takes an `(int, int)`. A function whose signature must be typed needs a type for every name in the pattern, from either place. The type of the whole pattern can be any type that can be destructured positionally: a tuple, or a type with a matching `deconstruct(...)` method. A formal argument list does not support the by-name group form (`(x = field, ...)`).

Functions are first-class values. A function literal has the same form as a function, without a name. The compiler usually *infers* its argument types and return type from the body and from the context of the literal, so you can usually leave out their annotations. You can write either one explicitly. A literal with one argument doesn't need parentheses around it. `A -> B` is the type of a function from `A` to `B`. You can name the parameters in a function type, as in `(line: string, column: int) -> int`. The names aren't part of the type: this is the same type as `(string, int) -> int`.

A function *type* has at most 16 parameters. So a function literal, or a named function used as a value, has at most 16 parameters. A named function itself doesn't have a limit, because it is never represented as a value of a function type unless it is used as a value.

A function literal captures variables from the enclosing scope, and so forms a closure. It captures an immutable `let` by value: the closure holds a copy of the value at the time the literal is constructed. It captures a `let mut` by reference: the closure and the outer scope share one variable, and either one can read or reassign it. A function literal refers to itself with the `rec` keyword:

```ghul
let twice = x => x * 2;
let apply_twice = (f: int -> int, i) => f(f(i));
let factorial = n rec => if n == 0 then 1 else n * rec(n - 1) fi;
```

A block-bodied function literal ends with a tail, exactly as a named function does. A final statement whose type is assignable to the return type is the value that the literal returns on fall-through. When the return type is written, or comes from the slot that the literal is assigned to, the compiler checks the tail against that type. When the return type is inferred and the body doesn't have a `return`, the tail decides the return type. A void tail doesn't decide the return type, so such a body is void, and it can end with a guard `if` like any void body.

A slot whose function type returns `void` decides the literal's return type, as any slot does. So a literal assigned to such a slot discards whatever its body produces, with either body form. Use this to pass a call whose result is not wanted where a function is expected:

```ghul
names |> each(name => seen.add(name));    // `add` returns a bool, discarded here
```

When several overloads take a function with the same number of parameters, the compiler chooses as follows:

- A body that produces a value goes to a parameter whose function type returns a value. A parameter whose function type returns `void` is chosen only when no other candidate fits. So a literal that returns a `bool` chooses a `(T) -> bool` parameter over a `(T) -> void` parameter.
- A written return type chooses directly: `name -> void => seen.add(name)` chooses the void parameter.
- Among parameters that all return a value, the type that the body produces chooses the parameter it fits. A literal that returns an `int` chooses a `(T) -> int` parameter over `(T) -> double` and `(T) -> long` parameters, however many there are.

A function literal's parameter can be a destructure pattern. You write the pattern in its own parentheses inside the parameter list: the outer parentheses are the parameter list, and the inner parentheses are the pattern. It is one parameter, unpacked into the names that the body uses, as for a named function:

```ghul
let pairs = [(1, 2), (3, 4)];

pairs |> map(((a, b)) => a + b);          // element types inferred from the sequence
```

The single-parameter shorthand without parentheses (`x => …`) cannot have a pattern, and cannot have a type annotation. Both need the parentheses. Unlike in a named function, the compiler usually infers the type of the whole pattern, from the sequence or slot that the literal is passed to, or from how the parameter is used. Write the type explicitly when the compiler can't infer it. As for a named function, the type can be any type that can be destructured positionally. You can spread the types across the elements instead, as in `((a: int, b: string)) => ...`, and the compiler infers the type of an element you leave untyped: `((a: int, b)) => a + b`. You can use the full type syntax for the type of the whole pattern:

```ghul
let add = ((a, b): (int, int)) => a + b;

entries |> each(((key, value): Collections.KeyValuePair[string, int]) =>
    write_line("{key}={value}"));
```

Patterns can nest and can contain discards. So `(((a, b), c)) => …` and `((_, b)) => …` are both valid, in plain and in asynchronous function literals.

You can also write a named function among the statements of a body. Such a nested function is a function literal assigned to a local variable with the function's name. So it captures, compiles and is called exactly as the equivalent `let` would be. The two spellings are interchangeable:

```ghul
process(xs: int[]) -> int is
    score(x: int) -> int is
        if x < 0 then
            return 0;
        fi

        x * 2
    si

    xs |> map(score) |> reduce(0, (a, b) => a + b)
si
```

A nested function's argument types and return type are optional, as on any function literal. On a namespace-scope function they are required, because not all of its uses are visible to the compiler. A nested function can have either body form. Its name is valid wherever a value of its function type is expected, as well as in a call:

```ghul
    halve(x) => x / 2;

    let apply_to_ten = (f: (int) -> int) => f(10);

    apply_to_ten(halve);
```

A nested function refers to itself by its own name, so it doesn't need `rec`. A literal inside its body refers to it by name too:

```ghul
    fact(n: int) -> int => if n <= 1 then 1 else n * fact(n - 1) fi;
```

A nested function is a local of the body it is written in. One that nothing refers to above its definition is defined from its definition onward. One that a statement or another nested function above it refers to exists from the start of the body, so a body can call a nested function written below the call, and nested functions can call each other in any order. If such a function uses a local that the body declares further down, it exists from just after that local instead, and a call above that point is an error. A named function written among a file's top-level statements is a namespace-scope function, not a nested one. One that leaves types out of its signature has them inferred, as described under [namespaces and `use`](#namespaces-and-use).

A call with `*` written for one or more of its arguments is a *partial application*: a function value with one parameter per `*`, in order, that makes the call with its parameters in those positions. The other arguments are evaluated once, where the partial application is written, not on each call:

```ghul
scale(x: int, by: int) -> int => x * by;

xs |> map(scale(*, 2));                   // the same as map(x => scale(x, 2))
let between_1_and_9 = between(1, *, 9);   // (int) -> bool
let product = scale(*, *);                // (int, int) -> int
items |> each(log.write(*));              // the receiver is evaluated once
```

The `*` is a whole argument of the call: `f(*, 2)` is a partial application. It belongs to the innermost argument list it is written in, so `f(g(*, 1), 2)` partially applies `g` and passes the result to `f`. An operator expression is a call of its operator, `a + b` being `+(a, b)`, so `*` as an operand partially applies the operator: `* + 1` is `x => x + 1`, `10 - *` is `x => 10 - x`, `* - *` takes two parameters, `- *` negates, and `xs |> filter(* < 3)` keeps the elements below three. The other operand is evaluated once, where the expression is written, and the operator is whichever the written operands would resolve to, a built-in, a static or an instance member alike. Only the operator node the `*` is an operand of becomes the function, so `(* + 1) * 2` multiplies a function by two and is an error. `??`, `/\` and `\/` evaluate their right operand only for some values of the left and cannot be partially applied. If an operand is expected, `*` is a placeholder when an operator, a comma, a closing bracket or the end of the statement follows; otherwise it is the prefix operator `*` applied to what follows. Operator characters run together into one operator, so `-*` is the operator `-*`: the negation is written `- *`. Each `*` takes its type from the formal it stands in, exactly as a bare `_` argument does, so the call is resolved as any call is, with the written arguments choosing the overload. If a function type is expected of the partial application (a declared slot, or a formal of the call it is an argument to), its parameter types type the `*` arguments first, one each in order. So the expected type can choose the overload even if the written arguments alone would not: `let halve: (double) -> double = scale(*, 0.5)` picks the `double` overload of `scale`. A `*` whose type the compiler can't determine, such as a lone `*` passed to an overloaded function without an expected type, is an error: write a function literal with a typed parameter instead. The callee can be a function, a method, a constructor, or a value of function type. You can't combine a `*` with `&|>` or `||>`.

A `*` can also be the receiver of a member access, written with a space: `* .name`. The function is the whole chain that follows the `*`, meaning its member reads, calls and indexing. It also includes the one operator that the chain is an operand of, if there is one: `words |> map(* .length)` is `map(w => w.length)`, `* .trim().to_upper()` is `s => s.trim().to_upper()`, and `people |> filter(* .age > 30)` is `filter(p => p.age > 30)`. A `*` written as an argument along the chain is a further parameter, after the receiver, so `* .starts_with(*)` is `(s, prefix) => s.starts_with(prefix)`. The other arguments along the chain are evaluated once, where the partial application is written. The space is required: operator characters run together into one operator, so `*.name` is the operator `*.` followed by `name`. You don't write anything to stand in for the receiver's type, so the type comes from the function type that the context expects, as `map` or `filter` gives it. Without an expected function type, `* .name` is an error.

A function declared `memo` caches its results by its arguments. Every call goes through the cache, including the function's calls to itself and calls through a function value taken from it, so the plain recursive definition is the memoised one:

```ghul
fib(n: int) -> long memo =>
    if n < 2 then long(n) else fib(n - 1) + fib(n - 2) fi

cost(i: int, j: int) -> int memo is
    ...
si
```

The key is the argument, or the tuple of the arguments when there are several, compared with `=~` and hashed with `get_hash_code`. A type that doesn't declare equality is compared by reference. A function without arguments computes its result once. There is one cache per function, kept for the life of the program, and its size isn't bounded. On an instance method the cache belongs to the instance, so each instance computes its own results and its cache is collected with it. A method of a generic class has one cache per instantiation. The cache is not safe to use from more than one thread at a time. `memo` doesn't change the signature: to callers and overload resolution, the function is an ordinary function. An absent argument is a key like any other. `memo` is an error on a function that returns nothing or returns a task, a constructor, a property, a generator, an async function, a function with `ref` or `out` parameters, a function with type parameters of its own, a struct or trait instance method, and a function without a body.

A function literal is memoised the same way. Write `memo` with the literal's other markers, `rec` and `pure`, in any order, after its parameters or its return type and before `=>` or `is`. Calls through `rec` go through the cache, and a nested named function's calls to itself by its name do too:

```ghul
let fib = (n: int) -> long rec memo =>
    if n < 2 then long(n) else rec(n - 1) + rec(n - 2) fi

paths(r: int, c: int) -> long memo =>
    if r == 0 \/ c == 0 then 1L else paths(r - 1, c) + paths(r, c - 1) fi
```

Each value a literal makes has a cache of its own: evaluating the literal again makes a function with an empty cache, and the cache is collected with the function. `memo` is an error on a literal that returns nothing or a task, a generator literal and an async literal. The compiler doesn't count the cache as a store, so a `memo` function whose body doesn't store anything is still store-free.

### members or global functions

Which form an operation takes follows one rule:

- An operation that belongs to one type is a member of that type: `s.trim()`, `xs.add(x)`, `m.contains_key(k)`.
- A member that doesn't take arguments, is cheap and doesn't allocate is a property: `s.length`, `xs.count`. A string's `count` is its `length`, in UTF-16 code units.
- An operation defined over a family of types is a global function, written with `|>` where it reads well. The families are the numeric types (`Ghul.Math`: `sqrt(x)`, `abs(n)`, `min(a, b)`), any sequence (`Ghul.Pipes`: `xs |> filter(f)`, `xs |> sort()`, `xs |> join(", ")`) and any parsable type (`parse[int](s)`).
- A collection is built from a sequence by its constructor: `xs |> LIST()`, `SET(xs)`.
- A static member is not the form to write. Write `sqrt(x)`, not `double.sqrt(x)`, and `xs |> join(", ")`, not `string.join(", ", xs)`. The exceptions are constants such as `int.max_value`, and `string.compare_ordinal`.

`words`, `runes` and `graphemes` are global functions although each reads one string: they produce sequences, and read best in a pipe. The character tests are properties, and the case mappings are methods: `c.is_digit`, `c.is_white_space`, `c.to_upper()`.

On .NET a `LIST` also has members .NET gives it that work over any sequence: `find`, `exists`, `true_for_all`, `for_each` and `convert_all`. The compiler reports a `[deprecated]` warning for each one and names its replacement. Write `|> find`, `|> any`, `|> all`, `|> each` and `|> map`, which work on every target. .NET's `LIST.find` returns the type's default value when nothing matches, where `|> find` returns an absent value.

*More detail on this section: [language details](docs/details.md#functions).*

## type definitions

See <https://ghul.dev/definitions.html#types>. ghūl has five kinds of user-defined type. All of them are declared at namespace scope. You can't declare a type inside another type.

### classes

A class defines a reference type. The class header is the class name, then optionally a colon followed by a superclass and any traits the class implements. The body is between `is` and `si`, and contains properties, methods and constructors:

```ghul
class PERSON is
    name: string;
    age: int;

    init(name: string, age: int) is
        self.name = name;
        self.age = age;
    si

    describe() -> string => "{name} is {age} years old";
si
```

A class can extend at most one superclass, and can implement any number of traits. `self` is the current instance. A constructor expression creates an instance: it is the type name called like a function, and it selects the matching `init` overload (`PERSON("alice", 30)`). A class without a declared superclass extends `object`. `==` on a class always compares references. To give a class structural equality, define `=~`, or request a synthesised one with the `@equality()` pragma. See [equality](#equality).

A class without the `@equality()` pragma and without its own `=~` doesn't have a `=~`. For such a class, `==` compares references. Structs and unions don't need a pragma: the compiler gives each struct and union equality when it doesn't declare its own. A struct is a value, so two structs with equal members are equal values. Two union values are equal when they hold the same variant and that variant's fields are equal.

A member whose type is not optional must be given a value. When a constructor leaves one or more such members unassigned on some path, the compiler gives one `field-definite-assignment` warning on the constructor's name. The warning names every member the constructor does not assign, because the object would hold null in a member that nothing else can set to null. Each unassigned member also has a related location at its declaration; for an auto-property, the location is the property, not its hidden backing field. An editor can show the related location as a link.

A constructor gets credit for the members it assigns itself. It also gets credit for the members assigned by methods it always calls on `self`. These calls don't give credit, because they do not always run or do not always reach that method:

- a call on only one branch of an `if`
- a call on another object
- a call to a method that a subclass can override

Members of optional type and members of value type are not checked, because neither can hold an unexpected null. Suppress the warning with `@suppress("field-definite-assignment")` on a file or on the constructor, or with `--suppress field-definite-assignment` for the whole project.

Two postfix modifiers control the class hierarchy:

- **`open`** allows subclasses in other assemblies. A class without `open` can only be subclassed in the assembly that declares it. A class in another assembly that extends it is a compile-time error. Use `open` when a library class is meant to be extended by other code. Removing `open` later breaks those subclasses. The closed hierarchy also helps type narrowing: on the else edge of an `isa` test, the compiler can list a closed class's subclasses.
- **`abstract`** means the class itself never exists as a runtime instance. Only its subclasses do. A direct constructor call (`Animal()`) on an abstract class is a compile-time error. Subclasses still call `super.init(...)` for shared initialisation. The compiler uses this when it narrows on closed hierarchies: when the root class is `abstract`, the else edge of `isa CAT(a)` excludes the root class, and can narrow to the single remaining subclass.

```ghul
class Animal abstract is
    init() is si
si

class CAT: Animal is
    init() is super.init(); si
    purr() -> string => "purr";
si

class DOG: Animal is
    init() is super.init(); si
    bark() -> string => "bark";
si

describe(a: Animal) is
    if isa CAT(a) then
        write_line(a.purr());
    else
        // `Animal` is abstract and `CAT`/`DOG` are the only subclasses,
        // so the compiler knows `a` is `DOG` here.
        write_line(a.bark());
    fi
si
```

The two modifiers are independent. `open` controls who can extend the class. `abstract` controls whether the class can be instantiated. A class can have both (`class Animal abstract open is ... si` is an abstract base that other assemblies can extend), either, or neither.

A method without a body, such as `foo();` or `foo() -> int;` without `is … si`, is **abstract**. It is a contract that a subclass must implement. It is not a method that does nothing. A class that declares an abstract method is abstract too. So constructing that class is an error, exactly as if its header had `abstract`. A concrete subclass that does not implement the method is an error, and the error names the method and the class that declares it. This rule does not apply to property accessors, `init` or static methods. An `init` or a static method without a body is a placeholder that throws when you call it (see [functions](#functions)). A write-only property has a synthesised getter without a body. The accessors of a property read and write its backing field, and do not declare anything.

The rule applies whether or not a trait implemented by the class supplies a default for the member. A class that declares the member again with no body removes the trait's default. The class is then abstract, its subclasses must implement the member, and `super` cannot reach the member, because no class in the chain implements it. To use the trait's default in a class, don't declare the member in that class.

`super.foo()` cannot call an abstract method. A super call names the base implementation directly, and an abstract method doesn't have one.

*More detail on this section: [language details](docs/details.md#classes).*

### structs

A struct defines a value type. Its syntax is the same as a class's, except that a struct doesn't have a superclass. A struct can implement traits. Copying a struct copies all of its fields:

```ghul
struct POINT is
    x: double;
    y: double;

    init(x: double, y: double) is
        self.x = x;
        self.y = y;
    si
si
```

`==` and `!=` are errors on every struct operand: a tuple, an imported `System.DateTime`, or a struct of your own. They compile to a single comparison of the value's bytes, which does not compare its fields. Use `=~` to compare structs by value.

For a struct that doesn't declare its own equality, the compiler synthesises `=~` and a matching `get_hash_code`. They compare the members that hold the struct's state: each auto-property and each `field`, in order, with that member type's own equality. A property with a body computes its value from the state, so it does not take part. A static member belongs to the type, so it does not take part either.

```ghul
struct PAIR is
    a: int;
    b: string;

    init(a: int, b: string) is
        self.a = a;
        self.b = b;
    si
si

PAIR(1, "x") =~ PAIR(1, "x")      // true
```

A bare member declaration such as `x: double;` declares an auto-**property**, not a field. A struct's property getter returns a *copy* of the struct. This matters when a heap object holds a struct: a change made through the property changes the copy, and the change is lost. So the compiler reports an error for a store through such a property. To change a struct member in place, declare a real field with the `field` modifier:

```ghul
class HOLDER is
    origin: POINT field;     // a real field, mutable in place
si
```

Code outside the type can read a field but not assign it or pass it by `ref`, unless the field is declared `field public`: `count: int field public` can be assigned and passed by `ref` from anywhere.

*More detail on this section: [language details](docs/details.md#structs).*

### primary constructors

A class or struct can declare its constructor parameters in its header. These are *primary parameters*. Each primary parameter becomes a parameter of the synthesised `init`. For a primary parameter that doesn't have a matching declaration in the body, the compiler **synthesises** a field or property with the same name and the parameter's declared visibility:

```ghul
class POINT(x: int, y: int) is
    show() => write_line("({x}, {y})");
si
```

is equivalent to

```ghul
class POINT is
    x: int;
    y: int;

    init(x: int, y: int) is
        self.x = x;
        self.y = y;
    si

    show() => write_line("({x}, {y})");
si
```

A **modifier** after the parameter's type changes the default visibility or storage. The modifiers follow the same rules as on a field or property declared in the body:

- `x: int public`: public read and write.
- `x: int protected`: readable in the declaring class and its subclasses.
- `x: int private`: the value is stored in the member `_x`, which is non-public under the rules in [naming conventions](#naming-conventions). The parameter keeps the name `x`. So code reads the member as `_x`, and the constructor argument is named `x`. A private member is not included in the synthesised `deconstruct`.
- `x: int field`: a plain field, not an auto-property.
- `x: int static`: a static member, not an instance member.
- `x: int init`: **the compiler doesn't synthesise a member**. The parameter is in scope only in the synthesised `init` and in any explicit `init(..)` body. Use this when the constructor uses its argument to compute something else (`init(.., other)` style).

A parameter named with a leading underscore (`_x: int`) has the same effect as `private`, by the naming convention, and follows the same rules. `_x: int private` is valid, and `private` doesn't change anything, because the name already makes the member non-public.

A declaration in the body with the same name as a primary parameter replaces the synthesised member, and receives the value that the synthesised `init` assigns. The names match by the same rule: `_foo` or `foo` matches the parameter `foo`. This is the *capture* form. These declarations capture the primary parameter `x`:

- the field shorthand `_x;`
- a property declaration named `_x` or `x` that doesn't have a read body or an assign body

A property with an accessor body is an ordinary member, not a capture. With a capture you can also give the member a private name (`_x;` for a primary parameter `x`) without a modifier.

```ghul
class POINT(x: int, y: int) is
    _x;
    _y;

    show() => write_line("({_x}, {_y})");
si
```

is also equivalent to the expanded `POINT` above, with the fields named `_x` and `_y`.

Primary constructors also support:

- **`super(expr, expr);`** as a declaration in a class body. It passes the given expressions to the superclass `init`. Each argument can be any expression whose free identifiers are primary parameters. Literals and names at namespace or type level are also in scope. So `super(null)`, `super(other.x)`, `super(LIST([elem]))` and `super(Source.LOCATION.reflected, owner, name)` are all valid. A primary parameter used by `super(...)` doesn't get a synthesised member, because its value goes to the base class.
- **`init(..)`**: an explicit body for the primary `init`. It runs after the synthesised field assignments.
- **`init(.., extras)`**: a secondary `init` overload. `..` expands to the primary parameters. The compiler adds a call to the primary `init` at the start of the body, so every captured member is assigned before the secondary body runs.
- **automatic `deconstruct`**: each publicly readable captured member becomes one `T ref` parameter of a synthesised `deconstruct`, in the order of the header. In .NET, the method has the name `Deconstruct`, for use from other languages. So `let (x, y) = POINT(3, 4)` works without a hand-written `deconstruct`. The compiler does not synthesise `deconstruct` when the class body declares a `deconstruct(...)` with any number of parameters, or declares any backtick-numbered property (`` `0 ``, `` `1 ``, ...). Either one means the author provides positional access.

```ghul
class DOG(name: string, breed: string): ANIMAL is
    _breed;

    super(name);

    init(.., trick: string) is
        write_line("the {_breed} can {trick}");
    si
si
```

When the body is empty, you can replace `is si` with a `;`:

```ghul
class POINT(x: int, y: int);

struct VECTOR(dx: int, dy: int);
```

Classes, structs and unions all support primary constructors. The [unions](#unions) section describes the union form.

### traits

A trait is ghūl's equivalent of an interface. A class or struct implements a trait by naming it in the header. It must implement every trait member that doesn't have a default. A trait member *can* have a default body. An implementing type inherits the default, and overrides the member only to change its behaviour. An override can call the default with `super`:

```ghul
trait Logged is
    log() is
        write_line("(no log message)");
    si
si

class NOISY: Logged is
    init() is si

    log() is
        super.log();
        write_line("plus my own message");
    si
si
```

A class extends one superclass and can implement many traits. Structs and unions implement traits the same way, with the same `: Trait, Other` header syntax. Every trait member of a union must have a default, or must be implemented by a property that the union supplies, because a variant's syntax doesn't have a place for a method body.

A trait declares properties and methods. A trait cannot declare fields: `field` in a trait body is an error. A bare trait property is read-only. To make a trait property assignable, give it an explicit assign accessor. An implementing type then implements it with a `public` property, which supplies both accessors:

```ghul
trait Counted is
    count: int, = v;      // readable and assignable
si

class TALLY: Counted is
    count: int public;
    init() is count = 0; si
si
```

`Ghul.Parsable[T]` is the trait of a type whose values can be read from text. On .NET it is `System.IParsable<T>`, and `Ghul.FormatProvider` is `System.IFormatProvider`, so the BCL's types satisfy it as they are. If you use it as a bound, generic code can call the type's static `try_parse` through the type parameter. The compiler resolves the call through the type argument, so you can make it only as `T.try_parse(...)` on a type parameter that the trait bounds, not on an instance or on the trait itself:

```ghul
read_or[T: Ghul.Parsable[T]](text: string, fallback: T) -> T is
    let value: T mut = _

    if T.try_parse(text, null, value ref) then
        return value
    fi

    return fallback
si
```

The global `parse[T](text) -> T?` is built the same way, and `use default` imports it. For a value type `T`, it returns the value that `text` holds, or null if `text` doesn't hold one: `parse[int]("42")` is 42 and `parse[int]("x")` is null. `T` can come from the type expected, as in `let n: int? = parse(line)`. On every target, `int`, `uint`, `long`, `ulong` and `double` are `Parsable`.

*More detail on this section: [language details](docs/details.md#traits).*

### unions

A union is a reference type whose value is one of several variants. Each variant has a name and an optional list of fields:

```ghul
union Tree is
    NODE(left: Tree, right: Tree);
    LEAF(value: int);
si
```

Construct a variant through the union name: `Tree.LEAF(123)`. A variant without fields is a *unit variant*. You refer to a unit variant by name, without parentheses. Each unit variant has one shared instance for each generic instantiation:

```ghul
union Color is
    RED;
    GREEN;
si

union Option[T] is
    SOME(value: T);
    NONE;
si

let c: Color = Color.RED;
let n: Option[int] = Option.NONE;
let n2: Option[int] = Option.NONE[int];
```

The compiler infers the type arguments of a unit variant from the context: the declared type of the variable, the parameter type of the argument, or the return type. It infers them in the same way as for the parenthesised constructor form. You need the explicit `[int]` only when the context doesn't give the type arguments. The parenthesised form (`Color.RED()`, `Option.NONE()`) is also valid, and returns the same shared instance.

If a construction of a generic type leaves out its type arguments, the compiler can build it at the type that its context expects. The compiler does this when two things are true: the type that the construction's own arguments give it doesn't convert to the expected type, and its arguments convert to the expected type's parameters. The context is the declared type of a variable, a return type, the parameter type of an argument, or the field type of another construction that takes this construction as an argument. So `Option.SOME(Cat("tom"))` passed to a parameter of type `Option[Animal]` is built as an `Option.SOME[Animal]`. On its own it is an `Option.SOME[Cat]`, which does not convert to `Option[Animal]`. `Result.OK(Option.SOME(Shape.CIRCLE(1.0)))` returned as a `Result[Option[Shape], Failure]` builds the inner construction as an `Option.SOME[Shape]`. A generic class is built in the same way: `Box(Cat("rex"))` passed for a `Box[Animal]` is a `Box[Animal]`. Type arguments written on the construction are kept, so `Option.SOME[Cat](Cat("tom"))` is an `Option.SOME[Cat]` wherever it is written.

A union's type parameters are covariant, contravariant or invariant as its fields use them, and a union can declare `[T: out]` or `[T: in]`, which the compiler checks against its fields. The variance converts one instantiation to another: an `Option[Cat]` is an `Option[Animal]` when `Option`'s parameter is covariant. A variant test written with type arguments, such as `isa Option.SOME[Cat](o)`, tests the value at those arguments. See [docs/generics.md](docs/generics.md).

To test which variant a union value holds, use `isa V(x)` or `if let v: V = x`. Both test the variant at run time. `if let` also declares `v` with the variant type, for use in the then-arm:

```ghul
if let node: Tree.NODE = tree then
    write_line("node: {node.left} and {node.right}");
elif let leaf: Tree.LEAF = tree then
    write_line("leaf: {leaf.value}");
fi
```

Both `isa V(x)` and `if let v: V = x` narrow `x` itself to the variant type. The narrowing applies in the then-arm, and after a guard that returns. On a union with two variants, both forms narrow `x` to the other variant in the `else` branch, so member access on `x` in the else arm resolves against that variant.

The compiler checks a `case` over a union value for exhaustiveness:

- On a `case` statement, the compiler reports a `non-exhaustive-case` warning for missing variants. On a `case` expression they are an error, because the expression must produce a value.
- `redundant-case-arm` reports an arm that matches nothing the earlier arms do not already match.
- `redundant-case-alternative` reports one of an arm's several patterns that matches nothing the earlier arms and patterns do not already match (see [case](#case)).
- `dead-case-else` reports an `else` arm that never runs, because the earlier arms cover every value.

These checks also apply to a `case` over `bool`, `bool?`, an optional union `T?`, a closed class hierarchy, and an enum. The values of a closed class hierarchy are its subclasses in the same assembly, plus the root class when the root class is concrete, because a concrete root class can be constructed.

An arm that names a unit variant as a value (`when Color.RED then`) covers that variant, exactly as `when _: Color.RED then` does, because a unit variant has one shared instance. A label in a `case` takes its type from the scrutinee. So a unit variant of a generic union doesn't need type arguments in a label: `when Option.NONE then` is valid over an `Option[int]`.

`case-needs-else` reports a `case` that doesn't have an `else` arm, if its arms can't cover its scrutinee in this way. It is a warning on a `case` statement, which then does nothing when no arm matches. It is a warning on a `case` expression whose expected type has a default value (a value type or `T?`). It is an error on any other `case` expression. A scrutinee that can be destructured and whose arms do not cover all combinations of its elements is reported in the same way, and the report names the combinations that no arm covers.

Unions have structural equality through the `=~` operator. Two union values are `=~` when they hold the same variant and the variant's fields are equal, field by field. Each field is compared as `=~` compares two values of the field's type anywhere else:

- with the field type's own `=~`, when the type defines one
- with the field type's `<>` compared to zero, when the type defines `<>` and no `=~`
- element by element, for an array or a list
- with the runtime's default equality comparer, in all other cases. So a class that overrides `equals` is compared with `equals`. A class without a declared or synthesised `=~` is compared by reference. A struct or tuple is compared field by field.

A field whose type is a bare type parameter is compared with the runtime's comparer for that type. That comparer uses whatever equality the type argument provides.

A union with exactly one variant that has fields of *its own* works as an option type: `u?` tests whether `u` holds that variant, and `u!` returns its value. Fields from a union primary-constructor header do not count as the variant's own fields. So a variant that has only the shared fields counts as a unit variant for this rule. In a union with several variants that have fields, a trailing `default` on one variant makes `?` and `!` act on that variant:

```ghul
union Result[T, E] is
    OK(value: T) default;
    ERROR(error: E);
si
```

`r?` is then true when `r` holds `OK`. `r!` returns the `OK` value, and throws if `r` holds `ERROR`. A default variant with one field unwraps to that field, by position; the field does not need to be named `value`. A default variant with several fields unwraps to the variant. `r ?? fallback` gives the same value as `r!` when `r` holds `OK`, and the fallback when it holds any other variant (see null-coalescing below).

A failed `!` throws an exception that holds what the value held instead. When the union has one other variant and that variant has exactly one field, that field is held. Otherwise the value itself is held. When the held value's type implements `Ghul.Error`, `!` throws `Ghul.ErrorException`. Its `error` is the held value, and its message is the error's `message`. Otherwise `!` throws `Ghul.UnwrapFailedException[T]`, whose `payload` is the held value. So `r!` on a `Result[int, string]` holding `ERROR("oops")` throws `UnwrapFailedException[string]` with payload `"oops"`. Catch the non-generic `Ghul.UnwrapFailedException` to handle any `UnwrapFailedException[T]` whatever it holds. An `ErrorException` is not an `UnwrapFailedException`. Inside `if r?`, `r` is narrowed to the default variant, so you can read its fields directly, without `!`. In the `else` branch, the compiler narrows `r` to the other variant or variants. This is the same narrowing that `isa OK(r)` does.

A failed `!` returns from the enclosing function instead of throwing when the union doesn't have a primary-constructor header, every variant other than the default one has exactly one field, and the function declares a return type of the same union. A function that declares a `Concurrency.Future` of that union counts too, whether or not it awaits. In a `Ghul.Result`, the error can have any type, so a failed `!` returns a `string` or an `int` too. In any other union, the type of each of those fields must also implement `Ghul.Error`. Otherwise `!` on a `Tree` with a default `LEAF` would return a `NODE` from every function that returns a `Tree`. The function then returns the same variant, holding the same error, at its own return type:

```ghul
read(path: string) -> Result[string, Failure] => ...

count_lines(path: string) -> Result[int, Failure] =>
    Result.OK(read(path)!.split('\n').count)
```

Here a `Failure` from `read` is returned from `count_lines` as `Result.ERROR(failure)`. The return leaves from wherever the `!` is, including from inside a call's arguments, a loop or a `try`. A `finally` on the way out runs, and a `catch` doesn't intercept the return. Each error must be assignable to the matching field at the function's return type, so a function returning `Result[int, Ghul.Error]` can return a `Failure`. If an error isn't assignable, the compiler reports `unwrap-error-not-returnable`. To fix it, widen the function's error type, or convert the error with `||>` before the `!`, as in `parse(text) ||> to_app()!`. If the return type is inferred, a failed `!` returns its error when another return of the function is of the same union: a `return`, or the value of an expression body, but not another `!`. The error joins the function's return type as a written `return Result.ERROR(error)` would, so `total(a: string, b: string) => Result.OK(parse(a)! + parse(b)!)` returns a `Result[int, ParseError]`. A function literal returns its error when the slot it is passed or stored in expects the same union, or a `Concurrency.Future` of it: `let f: (string) -> Result[int, ParseError] = s => Result.OK(parse(s)! + 1)`. Sometimes no slot fixes what the literal returns. This includes a generic function's slot, such as `map`'s, which takes its type from the literal. In that case the literal returns its error when its own return is of the union, as a named function does: `xs |> map(s => Result.OK(parse(s)!))` yields each `OK` and `ERROR`, typed `Result[int, ParseError]`; so do `xs |> map((s: string) => Result.OK(parse(s)!))` and `xs |> map(s => Result.OK[int, ParseError](parse(s)!))`. If the function's returns have types that don't join at the union, such as a `Result[int, Failure]` and a `Result[int, Fault]`, the function can't return the error, and this is also the error `unwrap-error-not-returnable`. A failed `!` still throws when the function's only other returns are of another type, so `length(s: string) => parse(s)! + 1` returns an `int`, and `xs |> map(s => parse(s)!)` still yields the values. It throws in a generator, in an inferred `async` function, in a file's top-level statements, and in a function that declares any other return type. To keep the throw in a function that returns a matching union, move the `!` into a function that returns some other type and call that.

What each operator does on a value of a union with a default variant, and on an optional:

| | union `u` with a default variant | optional `x` |
|---|---|---|
| `u?` | true when `u` holds the default variant | true when `x` is present |
| `u!` | the default variant's field; otherwise returns or throws the other variant's error | the value; throws when absent |
| `u ?? y` | the default variant's field, otherwise `y` | the value, otherwise `y` |
| `u?.m` | `m` of the field, in the default variant at the new type; other variants carried along | `m` of the value, or absent |
| `u &\|> f()` | `f(field)`, in the default variant at the new type, or `f`'s own union; other variants carried along | `f(value)`, or absent |
| `u \|\|> f()` | `f(error)`, in the other variant at the new type, or `f`'s own union; the default variant carried along | an error: use `??` |

Don't drop a value of a type marked `@Ghul.MustUse()` where you make it. `Ghul.Result` is marked, and so is every task: a `Concurrency.Future`, which is a `Task` on .NET, a `ValueTask`, or any other type with an async method builder. A type derived from a marked type is marked too, and so is each variant of a marked union. The compiler reports the warning `discarded-must-use` when a marked value is discarded: the value of an expression statement, the value of a function literal whose slot returns void, as in `xs |> each(x => save(x))`, and the call a partial application makes for an action slot, as in `xs |> each(save(*, path))`. Your code never waits for a discarded task, so you never see a failure in it: await it, keep it where something will, or pass it to `Concurrency.detach`, which lets it run unawaited and writes a failure to standard error. A discarded `Result` loses its failure: unwrap it with `!`, or test it with `?`, `if let` or `case`. To ignore a marked value deliberately, discard it with `let _ = expr`. `--suppress discarded-must-use` turns the warning off.

A union can declare a **primary-constructor header** for state that every variant shares. Each variant includes the shared parameters in its field list with `..`:

```ghul
union TRIVIA(location: LOCATION) is
    LINE_COMMENT(text: string, ..);
    BLOCK_COMMENT(text: string, ..);
    BLANK_LINE;
si
```

The primary parameters become fields of the union base class. So you can read `t.location` on any `TRIVIA` value, whatever its variant. A field declared in a variant, such as `text`, belongs to that variant only. The `..` can be at any position in the variant's field list. The order of fields in the synthesised constructor and in positional destructuring (`let (a, b) = trivia`) is the source order. If a variant doesn't have fields of its own, you can omit its field list (`BLANK_LINE;`), and the compiler treats it as `(..)`. A variant with its own fields must include exactly one `..`. This works in the same way as `..` in a class's secondary `init` ([primary constructors](#primary-constructors)).

A variant field with the same name as a property of a trait the union implements is that variant's implementation of the property. A read of the property through the trait, through the union type or through the variant type gives the field's value. Variants without such a field keep the trait's default:

```ghul
trait Failure is
    message: string => "no message";
si

union Lookup: Failure is
    NOT_FOUND(program: string);
    OTHER(message: string);
si

let failure: Failure = Lookup.OTHER("disk full");   // failure.message is "disk full"
let missing: Failure = Lookup.NOT_FOUND("ghul");     // missing.message is "no message"
```

The field's type must be assignable to the property's type. If it is not, the compiler reports an error rather than letting the field hide the property.

*More detail on this section: [language details](docs/details.md#unions).*

### enums

An enum is a set of named integer constants. The values start at 0 unless the members have explicit values. You refer to a member through the enum type: `Suit.HEARTS`. The enum type has a `PascalCase` name, and its members have `UPPER_SNAKE_CASE` names. A trailing comma after the last member is valid:

```ghul
enum Suit is
    HEARTS,
    DIAMONDS,
    CLUBS,
    SPADES,
si

enum Status is
    OK = 200,
    NOT_FOUND = 404,
si
```

Enum values support the relational operators and equality (`=~` and `==`). They are ordered by their integer values. `=~` also works on an optional enum, as on any other optional. You can import a single member by name, as in `use Some.Namespace.Suit.HEARTS;`, as well as use it through the type.

*More detail on this section: [language details](docs/details.md#enums).*

### partial and impl blocks

In a separate block, which can be in a separate file, you can add members to a type that is already declared. The type must be declared in the same assembly. The added members are real members of the type. They have full private access and normal virtual dispatch, and they behave exactly like members declared in the type's own body.

The runtime library uses one exception to this rule: with `--allow-member-injection`, a `partial` block inside `namespace Ghul.Internal` can add instance methods and read-only properties to a non-generic imported type. Each such member is compiled as a static that takes the receiver as its first argument. It isn't virtual, so it can't override another member and can't be overridden. A value-type receiver is passed by value, so the member cannot change it.

*More detail on this section: [language details](docs/details.md#partial-and-impl-blocks).*

### properties, methods, and visibility

A property is a name and a type, with optional getter and setter bodies. A property without bodies is stored in a hidden field. Any code can read a property. Only code in the type that defines the property can assign it. A property name that starts with `_` is non-public for reading too. How far non-public reaches depends on the `--underscore-access` policy (see [language details](docs/details.md#naming-conventions)).

The storage and visibility modifiers of a primary-constructor parameter also apply to a declaration in the body: `x: int public` for public read and write, `x: int field` for a plain field instead of an auto-property, and `x: int static` for a static member. The `field` modifier matters most on value types (see [structs](#structs)). `private` is the exception. On a primary-constructor parameter, `private` gives the member a different name from the parameter. A declaration in the body doesn't have a second name, so `private` on a body declaration without an accessor body is an error. Name the member `_x` instead.

Write the type's name before a static member, a union's variant or an enum's member: `Counter.limit`, `Shape.DOT`, `Color.RED`. If you write a value there instead, the compiler doesn't evaluate it. When that value comes from a call, as in `make_shape().DOT`, the call never happens, and the compiler reports an `expression-not-evaluated` warning.

```ghul
class COUNTER is
    _count: int;

    count: int => _count,
        = new_value is
            assert new_value >= 0 else "count must be non-negative";
            _count = new_value;
        si
si
```

An indexer is a property reached with `[` and `]`. It takes one or more arguments, declared between the brackets, and you read it as `x[i]` or `x[i, j]` and assign to it with `x[i, j] = v`. To read one that may not have a value at the index, write [`x[?i]`](#collections-and-pipes). The compiler chooses among the overloads of an indexer using all its arguments:

```ghul
class GRID is
    _cells: Collections.LIST[int];
    _columns: int;

    init(rows: int, columns: int) is
        _columns = columns;
        _cells = Collections.LIST[int]();

        for i in 0..rows * columns do
            _cells.add(0);
        od
    si

    [row: int, column: int]: int => _cells[row * _columns + column],
        = value is _cells[row * _columns + column] = value; si
si
```

A method is a function declared in a class, struct or trait. A method has an implicit `self`. A constructor is a method named `init`. A method is public unless its name starts with `_`. A method whose name starts with `_` is non-public under the `--underscore-access` policy. By default, only code in the declaring class can use it. The compiler enforces this.

## operators

See <https://ghul.dev/definitions.html#functions>.

An operator is a sequence of operator characters, which the scanner reads as one token. The ASCII operator characters are `! $ % ^ & * - + = | : @ ~ # \ < > . ? /`. Every non-ASCII character that Unicode classifies as a symbol is also an operator character. So `×`, `÷`, `∪`, `⊕` and `≠` are operator characters in exactly the same way as `*` and `+`, and an operator can use the standard notation for what it does.

A function whose name is an operator is used as an operator. An operator declared as a member takes its left operand as `self` and its right operand as its argument. An operator declared at namespace scope takes both operands as arguments. Use a namespace-scope operator to give an operator to a type you did not write:

```ghul
struct N(v: int) is
    ⊕(other: N) -> N => N(v + other.v);
si

⊗(a: N, b: N) -> N => N(a.v * b.v);
```

The compiler resolves an operator among the declarations that take the same number of operands as the use. A prefix `-` has one operand. So a member `-` with two operands (`self` and one argument) never matches a prefix `-`. Inside the type that declares such a member, the compiler still resolves a prefix `-` to the unary operator declared as a static member or at namespace scope.

An operator's precedence comes from its first character. A declaration cannot set it. So an operator that looks like arithmetic has arithmetic precedence. The exceptions are opening pairs: an operator opening with `**` is a power, and one opening with a doubled `<` or `>` is a shift. From highest to lowest precedence:

| level | characters |
|-------|------------|
| power | `**` |
| multiplication | `*` `/` `%` `×` `÷` `✕` `⊗` `⊘` `⊙` `⋅` `∗` |
| addition | `+` `-` `⊕` `⊖` `±` `∓` |
| bitwise | `&` `\|` `¦` `^` `∩` `∪` `⊻` `⊼` `⊽` |
| shift | `<` or `>` doubled |
| range | `..` `::` |
| thread-first | `\|>` `&\|>` `\|\|>` |
| relational | `=` `!` `~` `<` `>` `≠` `≤` `≥` `≈` `≉` `≡` `≢` `∈` `∉` `∋` `⊂` `⊃` `⊆` `⊇` |
| boolean | `∧` `∨`, and `/\` and `\/` |

`**` raises its left operand to the power of its right one, as `pow` does, and you reach it as you reach `pow`, through `use default` or ``use Ghul.Math.`**``. An integer or `bigint` base takes an `int` exponent. Any other mix of `int`, `long`, `single` and `double` operands widens to `double`. So `2 ** 10` is 1024, `2L ** 40` is a `long`, `x ** 0.5` is a square root, and both `1.5s ** 2` and `2 ** 3L` are a `double`. An integer power that does not fit its type throws `OverflowException`, where `*` wraps, and a negative integer exponent throws `ArgumentOutOfRangeException`. `**` binds tighter than `*`, so `2 * 3 ** 2` is 18. It groups to the left like every other operator, so `2 ** 3 ** 2` is `(2 ** 3) ** 2`, which is 64. The compiler warns about a chain like that, because mathematics groups a power to the right. Put parentheses around one pair to silence the warning. A prefix operator applies before `**`, as before any binary operator, so `-2 ** 2` is `(-2) ** 2`, which is 4.

`~` is the *match* operator: `value ~ pattern` tests whether a value fits a pattern value, such as a range, a set or a predicate. It isn't built in: it means what the `~` functions in scope define. In an expression, the compiler resolves it like any other operator, so `a ~ b` without a `~` for its operands is an error and doesn't fall back to `=~`. Its value is a `bool`. It is most useful in a pattern (see [case](#case)), which tests a value with whichever of `~` and `=~` fits it better. `~` doesn't have a negated form. `!~` is the negation of `=~`, not of `~`, so beside `~` it reads as "does not match" but still means "not equal".

```ghul
struct Below(limit: double public);

~(value: double, b: Below) -> bool => value < b.limit;

let cold = 3.5 ~ Below(4.0);    // true
```

The unary `\` is the bitwise complement of an integer. Its result has the operand's type: `\5` is `-6` for an `int`, `\0` is `-1`, and `\x` is `250` for a `ubyte` `x` of 5. `\` is the unary partner of the binary `&`, `|` and `^`. `!` is the logical not of a `bool`. The boolean operators `/\` and `\/` are each one token.

An operator is a function value wherever a function of its type is expected, whether it is declared as a function or built in (see [language details](docs/details.md#operators)). A built-in operator is an instruction rather than a method, so the compiler synthesises a function that applies it, once for each type it is used at in a function body. The name is written with the backtick escape: ``int.`+`` names the `+` of `int`, and a bare `` `+ `` names whichever `+` the expression `a + b` would resolve to if its operands had the parameter types of the expected function type. The compiler considers the same candidates and uses the same overload resolution, so it finds a `+` declared on the right operand's type or at namespace scope exactly as it would in the expression. So `xs |> reduce(0, `+)` sums an `int` sequence, and `pairs |> map(`+)` adds the elements of each pair. A bare spelling without an expected function type is an error, as is one for which no operator resolves. You can also call a bare spelling. The compiler resolves it from the written arguments in the same way as it resolves the operands of `a - b`, and each `*` stands for the matching parameter of the chosen operator: `` `-(10, *) `` is `x => 10 - x`, and `xs |> map(`+(*, 1))` adds one to each element. If every argument of a call is `*`, the compiler doesn't have anything to resolve it from, and the call is an error. `<`, `<=`, `>`, `>=`, `!=` and `!~` are derived from `<>`, `==` and `=~` and are not functions. An instance member is not a value, whether or not it is an operator, because it needs a receiver: ``string.`<>`` is an error. Use a function literal instead.

*More detail on this section: [language details](docs/details.md#operators).*

## equality

ghūl has two equality operators, and they test different things.

`==` and `!=` test whether two values are *identical*. For a scalar, identical means the same bits. For a reference, it means the same object. They compile to one machine comparison, and the following properties come from that:

- No type can overload or override `==`, so its behaviour does not depend on the operand types.
- `==` does not look inside a value, so its result does not depend on how deeply the value nests.
- `==` doesn't call anything, so it never throws. Comparing two absent optionals compares two nulls, and doesn't dereference anything.
- `==` does not walk a structure, so it costs the same on a very long string as on an `int`.

So `a == b` means one instruction, and a reader can understand it without knowing the operand types.

Because of this, `==` and `!=` accept only these operands:

- primitive scalars: the integer types, `single`, `double`, `decimal`, `bool`, `char`
- `bigint`, which `==` compares by value, as `=~` does. Like `decimal`, a `bigint` compares through its type's own equality rather than one instruction. The comparison never throws, but its cost grows with the size of the numbers, since every digit can matter.
- enum members
- references: `string`, `object`, any class, any trait, and `null` compared with one of these
- a bare type parameter. The type argument decides which of the above it is.

Any other operand is a compile error, and the error suggests `=~`. On a struct (a tuple, an imported `System.DateTime`, or a struct of your own), the single comparison would compare the value's bytes, not its fields. That would give wrong results without any error: a reference field would be compared by identity, and padding bytes would be compared.

**`==` on a `string` compares references, and this will not change.** Two strings with the same characters are `==` only when they are the same object. Two literals are usually the same object. Two computed strings usually are not. This definition is the only one that keeps the four properties above. Compare the characters of strings with `=~`.

The order of two strings follows .NET globalization. On .NET, `<>` and the relational operators compare strings by the current culture, as `String.CompareTo` does. `sort()`, `min` and `max` also compare by the current culture. The wasm and native targets behave like a .NET program configured for invariant globalization, which compares strings by UTF-16 code unit. So upper case sorts before lower case, and punctuation sorts by its code. To get the same order in a .NET program, set `<InvariantGlobalization>true</InvariantGlobalization>` in its project. `string.compare_ordinal(a, b)` compares by code unit in any program. The sign of its result is the same on every target. The size of its result depends on the target.

`=~` and `!~` test whether two values are *equal in meaning*. Each type defines what that means for its values:

```ghul
"hello" =~ "{"hel"}{"lo"}"      // true - same characters
"hello" == "{"hel"}{"lo"}"      // false - different objects
```

`=~` resolves on:

- primitive scalars, `char`, `bool`, `decimal` and enum members, which it compares by value
- `string`, which it compares by characters
- any type that declares `=~` as a member. This includes a class, struct or trait of your own, and any imported .NET type that implements `IEquatable[T]`. `System.DateTime` and `System.Version` get `=~` this way.
- any type that has a global `=~`. `=~(a: T, b: T) -> bool` at namespace scope gives `T` the operator without changing the type. Use this for a type you did not write, or for a tuple.
- a union, through its synthesised operator (see [unions](#unions))
- a struct whose state is all public and that doesn't declare equality of its own, through its synthesised operator. The operator compares member by member, with each member type's own equality (see [structs](#structs)).
- a class with an `@equality()` pragma, through its synthesised operator. The operator compares member by member and then compares the base class, with each member type's own equality (see [classes](#classes)).
- a tuple, element by element, with each element type's own equality, at any depth of nesting
- a `T[]`, so an array or a `LIST[T]` too. It compares the counts, then element by element, with each element type's own equality. So `[[1, 2], [3]] =~ [[1, 2], [3]]` is true, and two lists of a type that declares `=~` compare with that `=~`. Here, elements of a class that doesn't declare `=~` or `<>` compare by reference. The same comparison written directly on two such values is an error. A list of such values has a useful equality, but two such values alone don't have one.
- a type that declares `<>` but doesn't declare `=~`. An ordering defines equality, so `a =~ b` is `a <> b == 0`.
- a bare type parameter, through the runtime's comparer for the type argument

When more than one of these applies, the compiler uses the nearest declaration: a member operator first, then a global operator. The compiler uses the element-wise comparison and the comparer only when the type doesn't have a declared operator.

Some types don't have `=~`:

- a class that doesn't declare equality and doesn't request it with `@equality()`. Its `=~` does not resolve; `=~` does not fall back to identity.
- `object`
- a struct with any non-public state
- a struct that declares `get_hash_code`, or an `equals` that takes an `object`, without also declaring `=~`. Such a struct doesn't have `=~` until you declare one.
- a class, struct or union marked `@no_equality()` that does not declare `=~`

`@no_equality()` before a class, struct or union stops the compiler from synthesising its `=~`, `get_hash_code` and `equals(object)`. You can then declare its equality in a [`partial` or `impl` block](#partial-and-impl-blocks). This is the only way to give a union its own equality, because a union's body holds only variants. Without the pragma, a block that declares `=~`, `get_hash_code` or an `equals` that takes an `object` for a type with synthesised equality is an error (`synthesized-equality-redeclared`). The compiler writes the .NET `Equals` bridge only for an operator declared in the type's own body, so a hash-based collection uses an operator declared in a block when the block implements `Ghul.Equatable[T]`:

```ghul
@no_equality()
union Pair is
    OF(a: int, b: int);
si

impl Ghul.Equatable[Pair] for Pair is
    =~(other: Pair) -> bool pure => total() =~ other.total()
si

partial Pair is
    get_hash_code() -> int pure => total()

    total() -> int pure =>
        if let p: Pair.OF = self then p.a + p.b else 0 fi
si
```

Using `=~` on a type that doesn't have one is a compile error, and the error names the operand types. A `SET` is not compared element by element, because set equality ignores order. Use `set_equals` to compare sets. A pipe doesn't have `=~`.

A type that defines `=~` must also define `get_hash_code`. The two belong together, and .NET collections check the hash first. [.NET interop](#net-interop) covers the `Ghul.Equatable[T]` contract, the `Equals` bridge, and why the compiler cannot synthesise the hash.

`=~` handles null; `==` doesn't need to. Two absent values are equal. An absent value and a present value are not equal. An operator body doesn't run in either case. See [optional types](#optional-types).

This applies wherever `=~` is defined: `a =~ b` resolves on `T?` exactly when it resolves on `T`, and gives the same result for two present values. So an optional enum, an optional tuple and an optional `T` compare like any other optional, without narrowing first. Declaring `=~(a: T, b: T) -> bool`, as a member or as a global, is enough to make `T? =~ T?` work.

On scalars and enums, `==` and `=~` give the same result. On every other type, the two give different results, or only one of them is defined. `=~` is the operator that means "equal" in the usual sense. Use `==` when the question is identity, or when the cost of the comparison matters.

## optional types

See <https://ghul.dev/language-basics.html#optional-types>.

A type followed by `?` is an *optional* type. A value of type `T?` is either present or absent. The type without the `?` is non-optional. The postfix `?` operator tests whether an optional holds a value. The postfix `!` operator returns the value. `!` is rarely needed: `if x?` narrows `x` to its non-optional type, and `if let` tests an optional and assigns its value to a new variable in one step.

```ghul
let name: string? = lookup();

if name? then
    write_line("hello, {name}");   // name is non-optional string here
fi
```

Optional types work for reference types and value types. The compiler represents `T?` in one of three ways:

- a nullable reference, for a reference type
- `Nullable[T]`, for a value type
- `MAYBE[T]`, for an unconstrained type parameter. So you can write `T?` even if `T` can be either kind of type.

The representation is an implementation detail. All three behave the same way. A value of one representation is accepted wherever another representation is expected, when it is assigned, passed or returned, and the compiler converts it at that point. The compiler owns this `MAYBE[T]`. If you write `Ghul.MAYBE[T]` yourself, you get the plain struct of that name. That struct is not an optional type, and is not assignable to a `T?`.

The three representations are distinct in one place: as a type argument of another type. Over an unconstrained `T`, `LIST[T?]` is `LIST[MAYBE[T]]`, and is not `LIST[string?]` for any `T`. A function type is a generic type too. So a value of type `(int) -> string?` is not a `(T) -> U?` for any `U`. The compiler can't convert a type argument. So a call that must infer `U` from a *stored* function value of a fixed type such as `(int) -> string?` does not resolve. A function whose own return type is `U?` over a type parameter has the same representation, and is accepted.

A function referred to *by name* is accepted whatever representation its signature uses. A function name is not yet a value. When the function's signature and the parameter's function type describe the same call and differ only in the representation of an optional position, the compiler wraps the function in a literal with the parameter's exact type, and converts at that literal's boundary. So `bind(unit(8), halve)` resolves when `halve` returns `int?`. It also resolves in the other direction, when the parameter uses the reference representation. A function type that differs in anything other than the representation is still an error.

A function literal with an inferred return type doesn't have a fixed representation. When the literal is passed to a `(T) -> U?` parameter, its return type takes the parameter's representation, whatever the body produces. So `bind(4, n => n + 1)` and `xs |> find_map(x => lookup(x))` both resolve. A `string?` or a bare `int` from the body is converted at the literal's return. The same holds for such a literal stored in a variable that doesn't have a written type and isn't marked `mut`: `let f = n => lookup(n)` followed by `bind(4, f)` resolves. The literal takes its type from the first use that needs a type the literal would not otherwise have. A second use that needs a different representation is still an error.

You can assign a non-optional `T` to a `T?` without writing a conversion. Assigning a `T?` to a `T` is an error. To use a `T?` where a `T` is expected, narrow it first:

- `if x?` and `if let` narrow `x` inside the guarded region.
- `x!` asserts that `x` is present, and throws if it is absent.
- `x ?? _` gives a non-optional fallback value when `x` is absent.

Reading a member, iterating (`for x in xs`) or indexing (`xs[i]`) through an optional value that flow analysis has not proved present is an error. Such a value can be a local or member path that is not narrowed, or a call result. This error has the same status as passing a `T?` where a `T` is required, because it is the same fact about the same static type. So it doesn't have a slug you can suppress or a severity you can change. To read through the value, narrow it first (`if xs?` or `if let`), or use `x?.y`, `x.has_value` or `x!`.

A narrowing of a field or property ends at a call that could change it (see [narrowing](docs/narrowing.md)). This includes a call to a library function, such as `join`, if the function runs an override in your program and the override assigns to a field or property. In library code, the compiler keeps a narrowing across calls to members such as `to_string` and `get_hash_code`. So if your override of one of them assigns to a field or property, the compiler gives a `store-in-trusted-override` warning. Declare the override `pure` if the assignment is safe.

`!` on a value that is not optional is an error (`cannot unwrap this`), because there isn't anything to unwrap.

When flow analysis has proved a value present, for example inside an `if x?` or `if let` region, a further `!`, `?` or `?.` on that value gives a warning: `redundant-unwrap`, `redundant-presence-test` or `redundant-coalesce`. To fix the warning, remove the operator. To suppress it, use `@suppress("<code>")` on a declaration or a file, or `--suppress <code>` for the whole project. `--warn-as-error`, `--warn-as-info` and `--warn-as-hint` change a slug's severity.

`?` or `?.` on a non-optional *value type* is an error, because a struct is never null and there isn't anything to test.

On a non-optional *reference*, a `?` presence test is redundant because the type guarantees presence. It gives a `presence-test-non-optional` warning. Inside an `assert` condition the compiler doesn't report a warning, because it treats the test as deliberate. `?.` on a non-optional reference is valid. It is a defensive null test, for a null that can arrive despite the static type, for example from a reflected .NET API. Comparing such a value with `null` is not the same test. `null` is a value of optional types only, so `x == null` and `x != null` on a non-optional operand are errors. Write the defensive test as `x?` or `x?.y`.

A type with `has_value` and `value` properties is treated as optional. `?` uses those properties on any such type. `!` uses them only on a struct.

An operator declared on a type takes its left operand as `self`, and `self` always holds a value. So no such operator accepts a left operand that may be absent. `a - b` with an `a: T?` that is not narrowed does not resolve, in the same way that passing that `a` to a non-optional parameter does not. Narrow the operand first, or call the operator through `a!`. `=~` and `!~` are the exception, whatever the operator declares: the compiler writes null checks around the call, so an absent left operand gets a result and is not dereferenced. To declare any other operator that accepts an absent left operand, declare it at namespace scope with an optional first parameter. The left operand is then an argument, not a receiver.

The `?.` operator is *coalescing* member access. `a?.b` reads `b` from `a` when `a` is present, and gives the absent value when `a` is absent. The result is always optional: a non-optional member type `U` becomes `U?`, and an optional member type `U?` stays `U?`. The receiver can be an optional reference type or an optional value type (`T?` represented as `Nullable[T]`). When flow analysis has narrowed the receiver to non-optional, `?.` always reads the member, and gives a `redundant-coalesce` warning, because a plain `.` does the same. On a receiver that is never optional, `?.` is an error for a value type (`receiver is not optional`), and is valid for a reference type, as a defensive null test.

```ghul
let p: PERSON? = find(id);
let name = p?.name;              // string?
let length = p?.name?.length;     // int? — chained coalesce
let title = p?.describe();       // string? — method call short-circuits too
```

Method calls work with `?.` in the same way. `a?.foo(args)` calls `foo` when `a` is present, and gives the absent value otherwise. When `a` is absent, the argument expressions are not evaluated. A call to a void method does nothing when the receiver is absent. A function-typed field or property called through `?.` (`a?.callback()`) is not called when the receiver is absent.

The `??` operator is *null-coalescing*. `a ?? b` returns `a` when `a` is present. Otherwise it evaluates and returns `b`. The right operand is evaluated only when needed. `??` is right-associative, so `a ?? b ?? c ?? d` parses as `a ?? (b ?? (c ?? d))`. Each intermediate result is optional until a non-optional fallback ends the chain. The result type is the least upper bound of the left operand's non-optional type and the right operand's type. The result type is optional if and only if the right operand is optional. So a chain that ends with a plain `T` returns `T`, and a chain of optionals returns `T?`. `??` works with all three representations: an optional reference `T?`, an optional value type `T?` (`Nullable[T]`), and `MAYBE[T]` for an unconstrained `T?`. The operands can use different representations. The compiler chooses the result's representation from the least upper bound of the non-optional types, and converts each operand to it. In a condition, `x ?? false` on a `bool?` treats an absent value as false.

`??` acts in the same way on a union that `?` and `!` act on: one with a default variant, or an option-shaped union with one variant that has fields. Whatever the union is called, `u ?? b` gives the default variant's field (the variant itself if it has several fields) when `u` holds the default variant. Otherwise it evaluates and returns `b`. The result's type is the right operand's type, which the field must fit: `find(n) ?? 0` on a `Maybe[int]` is an `int`. `??` also accepts a right operand of the same union, or of one of its variants. In that case the compiler rebuilds the field as that union's default variant, so `find(n) ?? Maybe.NOTHING` stays a `Maybe[int]`. A `null` right operand gives the field made optional, as `??` after an optional does: `find(n) ?? null` on a `Maybe[int]` is an `int?`, and on a `Maybe[string?]` a `string?`. A right operand that doesn't fit any of these is the error `coalesce-operand-mismatch`. A left operand that flow has narrowed to one of the union's variants is treated as the union. A right operand that never completes, such as `(throw Ghul.Exception("missing"))`, runs only when the left holds another variant, and the result is the field's type.

`=~` can compare values that may be null, without narrowing first. The compiler writes the null checks around the call. Two absent values are equal. An absent value and a present value are not equal. `!~` is the negation of the whole result, so `!~` on two absent values is false:

```ghul
let present: THING? = THING(3);
let absent: THING? = null;
let also_absent: THING? = null;

present =~ absent;          // false
absent =~ also_absent;      // true
absent !~ also_absent;      // false
```

*More detail on this section: [narrowing](docs/narrowing.md#optional-types).*

## control flow

See <https://ghul.dev/control-flow.html>. Most control-flow statements contain one or more blocks. Each block is a scope.

An `if` statement is `if` ... `then` ... `fi`, with optional `elif` and `else` clauses. `else` is the last clause, so an `elif` or a second `else` after an `else` is an error. `if` is also an expression. As an expression, every branch must produce a compatible type. An `if` expression without an `else` produces an optional of the branches' type. Its value is present when a branch runs, and absent when no branch runs. A loop expression gives the same absent value when it ends without a value. An `if` expression needs an `else` when the context expects the non-optional type, and when every branch diverges:

```ghul
if x > 0 then
    write_line("positive");
elif x < 0 then
    write_line("negative");
else
    write_line("zero");
fi

let sign = if x >= 0 then "non-negative" else "negative" fi;
```

### type narrowing

When the compiler can tell from an `if` or `while` condition that a local variable has a more specific type, it gives the variable that type in the branch or loop body. The common cases are an `isa` test for a class or variant, and a `?` presence test on an optional:

```ghul
if isa CAT(a) then
    // a is narrowed to CAT
    write_line(a.purr());
fi
```

For a union with two variants, the `else` branch narrows to the other variant. The same applies to a class hierarchy declared in this assembly without `open`: when the test excludes one direct subclass, the compiler narrows the variable to the other subclasses in the `else` branch. If the root class is `abstract`, only its subclasses exist at run time. Then the narrowing can reach one single subclass, and code can use members that only that subclass declares. A concrete root class remains one of the possible types. The narrowing is still sound, but code can use only the members that the root class declares.

Narrowing follows control flow. If a guard rejects a type and then leaves the block with `return`, `throw`, `break` or `continue`, the code after the guard is narrowed too.

Assignment also narrows. When the assigned value's static type is strictly more specific than the variable's declared type, the variable has the more specific type from the assignment onward. This applies to a local variable, a global variable and a top-level `let`. A write to a field or property of a type does not narrow it:

```ghul
let pet: Animal mut = CAT();

pet = DOG();
write_line(pet.bark());   // pet is DOG here
```

*More detail on this section: [narrowing](docs/narrowing.md#type-narrowing).*

### if let

`cast T?(x)` converts `x` to a `T`. When `x` is not a `T`, it gives the absent value and does not throw. You can then check the result with a presence test. `cast T(x)`, without the `?`, is a checked cast. When `x` is not a `T`, it throws `Ghul.InvalidCastException` at the cast, so a null never reaches a variable whose type says it is never absent. The `cast-may-throw` warning marks such a cast. Two kinds of target type do not throw and still give a value:

- A value type gives that type's default value.
- A type parameter can be either a reference type or a value type, so the cast cannot check it. Inside a generic, `cast T(x)` can still put an absent value in a non-optional variable.

On the .NET and native targets, `cast` also converts between an address and a pointer. `cast int ptr(w)` makes an `int ptr` from a `word` or a `uword`, `cast ubyte ptr(p)` makes a pointer to another element type, and `cast word(p)` gives the address back. The cast changes the type and leaves the address as it is. Postfix `!` reads and writes through a pointer as it does through a `T ref`: `p!` reads the value at the address, and `p! = v` writes it. The compiler can't check that a pointer is valid, so it reports an `unsafe-pointer` warning at each cast that makes a pointer, and at each read or write through one. Suppress it with `@suppress("unsafe-pointer")` on the declaration that relies on the pointer. You can compare two pointers with `==` and `!=`, and order them by address with `<`, `<=`, `>`, `>=` and `<>`. `p + n` and `p - n` move a pointer by `n` elements, where `n` is a `word`, so `(p + 2w)!` reads the third element; an `int` doesn't widen to a `word`, so write `p + word(i)` for an `int` count. `p - q` gives the number of elements between two pointers, as a `word`. `int ptr(w)` isn't an expression, so always write the cast. The wasm target doesn't have pointer types.

On the .NET and native targets, you can also cast an address to a function type, to call the machine code there: `let add = cast (ubyte, ubyte) -> ubyte(w)` makes a function from a `word`, a `uword` or a pointer, and `add(7ub, 12ub)` calls it with the C calling convention. Each parameter and the result must be a number, a `word`, a `uword` or a pointer, and the result can also be `void`. The compiler can't check that the code at the address takes those arguments, so it reports an `unsafe-pointer` warning at the cast.

`if let` combines a cast and a presence test in the `if` condition. The condition is a `let`. The then-branch runs only when the value is present. The new variable is narrowed, and in scope, only in the then-branch. A type on the variable makes the condition a type test. `elif let` adds further tests:

```ghul
if let c: CAT = a then
    write_line(c.purr());
elif let d: DOG = a then
    write_line(d.bark());
else
    write_line("some other animal");
fi
```

The tested type can be a value type. On an `object`, `if let i: int = o` matches a boxed `int`. On an `int?`, it matches a present value. On a plain `int` or `long` there isn't anything to test, and the type is an error.

Without a type, `if let` tests only that the value is present. This is the usual way to use an optional, because the variable has the non-optional type in the branch. The `let` can also destructure:

```ghul
if let line = reader.read_line() then
    write_line("read: {line}");
fi

if let (name, _) = lookup(id) then
    write_line("found {name}");
fi
```

A leaf of a destructure can be a literal: an integer, float, string, character or boolean literal, `null`, or a qualified enum member name. Such a leaf is a test for equality with the value at that position, and doesn't declare a variable. The arm runs only when every literal leaf matches, and every named leaf gets its value. The test compares as `=~` does. So a string leaf matches by content, not by identity, and a leaf never matches an absent value at an optional position. A `null` leaf is a presence test, not a comparison, and matches an absent value in all three optional representations. A `case` `when` label makes the same comparison:

```ghul
if let (1, name) = pair then
    write_line("first is one: {name}");
fi

if let (Color.RED, label) = entry then
    write_line("red: {label}");
fi
```

A bare name as a leaf declares a variable, so it always matches and never tests. A leading `~` makes the leaf a test: the value at that position must equal the value that the name already holds:

```ghul
use Colour.RED;

if let (~RED, label) = entry then
    write_line("red: {label}");
fi

if let (~expected, name) = pair then
    write_line("expected: {name}");
fi
```

The compiler reads the marked value at the pattern, so the value does not need to be a constant. A local variable, a parameter and a field all work. A dotted name cannot express these. `~` is valid on any leaf that is a valid value to match. So you can write `~` on a literal or a dotted name, but it doesn't have any effect there: `(~1, s)` and `(~Colour.RED, s)` match exactly as `(1, s)` and `(Colour.RED, s)` do.

A `~` can also mark an expression. The leaf tests the value at its position against that expression. The expression is parsed as a call argument is, and ends at the `,`, `)` or `]` that ends the element, so `(~Below(0.0), s)`, `(~0..10, s)`, `(~limit + 1, s)` and `(~xs[0], s)` don't need parentheses. `~(` opens a parenthesised expression, so `~(a, b)` is a marked tuple value. A run of operator characters is one token, so a marker before an operator takes a space or parentheses: `(~ -1, s)` or `(~(-1), s)`, and `~ * < 3`. A leaf is tested in the same way as a `when` label: with whichever of `~` and `=~` fits better.

A function literal or a partial application as a pattern value is a predicate. A `~` that takes a function can call this predicate on the value at that position. Its parameter takes that value's type, as it would take a function parameter's type as a call argument:

```ghul
~[T](value: T, test: (T) -> bool) -> bool => test(value);

let kind = case (a, b)
when (~x => x % 2 == 0, _) then "first even"
when (_, ~ * < 3) then "second small"
else "other"
esac;
```

A placeholder covers only the operator it is an operand of, so `~(* % 2 == 0)` compares a function with zero and is an error, as it is in an argument list. Write `~x => x % 2 == 0`.

A leaf tested with `=~` counts towards exhaustiveness exactly as the same leaf without `~` does. Marked enum members and booleans can cover their whole set of values. If a leaf's value comes from a set too large to list, the `case` needs an `else`. A `case` that has a leaf tested with `~` also needs an `else`.

Matching leaves (literal, dotted or marked) are valid only in refutable contexts: `if let`, `while let` and `case` `when` patterns. A plain `let` with a matching leaf is an error, because the test would never run. For the same reason, `~` is an error on a formal argument and on a function literal parameter, where a leaf can only declare a variable. `~` is also an error on a sequence pattern, `~[...]`; it is valid only on a leaf.

*Guards* add conditions, after the test, separated by `/\`. The new variable is in scope in each guard:

```ghul
if let c: CAT = animal /\ c.is_friendly then
    write_line("friendly cat: {c.name}");
fi
```

The clause's presence test runs first. If it succeeds, each guard runs in source order, with the narrowed variables. If the test or any guard fails, control goes to the next `elif` or `else` arm. The clause's initializer is everything before the first `/\`, and everything after it is a guard. So a top-level `/\` in an `if let` always separates guards. The other reading would give the initializer the type `bool`, which is never refutable.

One `if let` can have several clauses, separated by commas. The then-arm runs only when every clause's presence test and optional `/\` guard succeed. Each clause's initializer can use the variables of the earlier clauses, so values flow from left to right:

```ghul
if let outer = holder, inner = outer.value then
    write_line("inner: {inner.label}");
fi

if let c: CAT = a, d: DOG = b then
    write_line("a cat and a dog: {c.name} and {d.name}");
fi
```

When any clause's test or guard fails, control goes directly to the next `elif` or `else` arm. The earlier clauses' variables are not in scope there.

When the tested value is a member path, and the variable can have the same name as the last part of the path, you can omit `name =`. `if let x.y.z` declares `z` and assigns it the value. It tests the path's own optionality, exactly as the full form `if let z = x.y.z` does. `if let path: T` does the same with a type test. The short form works with guards, comma-separated clauses and `while let` exactly as the full form does:

```ghul
if let order.customer then
    write_line("customer: {customer.name}");     // customer = order.customer
fi

if let zoo.pet: CAT /\ pet.is_friendly then
    write_line("{pet.name} says meow");
fi

while let queue.head do
    process(head);
od
```

The short form needs a path. For a bare optional local, `if x?` narrows the local itself, so no new name is needed.

ghūl doesn't have a `match` keyword. Variant tests, narrowing, `if let` and `case` patterns do the same work.

### loops

`while` tests its condition before each iteration. `do` ... `od` is an unconditional loop, which ends at a `break`. `for` iterates over any iterable value: a range, an array, a list or a map. The loop variable has the element type, and can be destructured:

```ghul
while counter < 5 do
    counter = counter + 1;
od

for i in 1::5 do
    write_line("number {i}");
od

for (key, value) in dictionary do
    write_line("{key} = {value}");
od
```

Some values are both a sequence and their own iterator, such as a generator. A `for` loop reads such a value through the iterator the value returns, so each loop over the value starts at its beginning. A `for` loop reads a struct iterator, such as a range, directly. Every loop supports `break`, which ends the loop, and `continue`, which goes to the next iteration. A loop doesn't dispose anything that it iterates. For a sequence that holds a resource, see [collections and pipes](#collections-and-pipes). A list changed while a loop reads it gives undefined results, never an unsafe memory read.

The range operators work in any expression. `..` includes its start and excludes its end: `0..3` is 0, 1, 2. `::` includes both: `1::5` is 1 to 5. The from-the-end forms (`..<`, `::<`, `..<<`, `::<<`) are for indexing, not iteration (see [arrays](#types-and-literals)).

Any loop (`for`, `while`, `do`) can have a label: an identifier and a colon before the loop. `break` and `continue` can name the label of the loop they act on. So an inner loop can end or continue an outer loop:

```ghul
outer: for i in 0..3 do
    for j in 0..3 do
        if j > i then
            continue outer;    // next i
        fi

        if i == 2 then
            break outer;       // exits both loops
        fi

        write_line("i {i} j {j}");
    od
od
```

It is a compile error if a `break` or `continue` names a label that doesn't belong to an enclosing loop.

### loops as expressions

Every loop form is also an expression, of optional type `T?`. `break E` ends the loop with the value `E`. When the loop ends without a `break E`, because the condition is false or the iterator doesn't have any more elements, its value is absent:

```ghul
let found: int? = for x in xs do
    if pred(x) then break x fi;
od;

if let hit: int = found then
    write_line("found {hit}");
fi
```

The loop's type is the least upper bound of the types of all `break E` values, made optional. Ending normally and `break null` give the same result. A bare `break` ends the loop without a value. All three give the absent value:

```ghul
let name: string? = while remaining do
    let line = read_line();

    if !line? then break null fi;      // same as falling off the end
    if is_interesting(line) then break line fi;
od;
```

When the context expects an optional type (a typed `let`, a call argument or a return), the loop's element type comes from the context. Each `break E` expression is then inferred against the non-optional type, like any other expression in that position.

A `break E` gives its value to the innermost enclosing loop *that is used as an expression*. The `break` ends every loop between it and that loop. So one `break` can carry a value out of several nested loops to the loop that produces the value:

```ghul
let hit: (int, int)? =
    for x in rows do
        for y in cols do
            if good(x, y) then break (x, y) fi;
        od;
    od;
```

A `break E` without an enclosing loop used as an expression is a compile error, in the same way as returning a value from a void function.

A loop with a label is a statement. A loop with a `label:` prefix cannot be used as an expression. To exit from deep inside nested control flow with a value, use a parenthesised block and `return` (see [block expressions](#block-expressions)).

A `while` condition narrows the loop body in the same way that an `if` condition narrows its then-arm. In `while xs? /\ i < xs.count do xs[i] …`, `xs` has its non-optional type inside the body. In `while isa CAT(a) do a.purr() od`, the body calls a member that only `CAT` has, without a cast.

`while let` is the loop form of `if let`. The loop runs while the refutable clause matches. The declared names are in scope, with new values, on each iteration. All the `if let` forms work:

- a presence test: `while let line = reader.read_line() do …`
- a type test: `while let c: CAT = a do …`
- a destructure
- `/\` guards: `while let c: CAT = a /\ c.has_whiskers do …`
- several clauses separated by commas: `while let x = a, y = b do …`. Every clause must succeed on each iteration.

The loop ends when any clause's test or guard fails.

### case

`case` chooses an arm by the value of its scrutinee. Each `when` has either a list of expressions to compare for equality (literals, enum members, named constants) or a pattern. `else` matches every other value. The `case` ends with `esac`. Control never falls through from one arm to the next. `then` starts the body of each arm:

```ghul
case status
when 200 then
    write_line("ok");
when 500, 501, 502 then
    write_line("server error");
else
    write_line("other");
esac
```

A `when` with a list of expressions matches its labels by value. Each label is tested with whichever of `~` and `=~` fits the scrutinee's type and the label's type better, by the same overload resolution an expression uses: the operator whose parameters need less conversion wins, and `~` wins an exact tie. The `=~` operator that takes part is the one that `a =~ b` would resolve to, whether it is declared at member scope or at namespace scope. If neither operator applies, `case` compares the scrutinee with the label as `=~` does. If the type doesn't have an `=~`, `case` uses `<>`. A label that neither matches nor compares, such as a `string` label on an `int` scrutinee, is an error. A label can carry the `~` marker, but there the marker doesn't change anything, so `when ~Below(0.0) then` and `when Below(0.0) then` are the same arm. A function literal or a partial application as a label takes its parameter type from the scrutinee, for a `~` that calls it:

```ghul
~[T](value: T, test: (T) -> bool) -> bool => test(value);
~(value: int, r: Ghul.Range[int]) -> bool pure => value >= r.from /\ value < r.to;

let size = case n
when x => x > 100 then "big"
when 0..10 then "small"
else "medium"
esac;
```

The compiler can't tell which values a `~` arm covers, so a `~` arm never completes a closed set: a `case` over a `bool` with a `~` arm still needs arms for `true` and `false`, or an `else`. Otherwise `case` compares as before. So a `string` scrutinee, and a scrutinee of a user type that declares `=~`, compare with labels by content, not by identity. An optional scrutinee compares in the same way. `=~` handles null, so a `T?` scrutinee matches a non-null label only when it holds an equal value, and never throws on an absent value. A `when null` label matches an absent value in all three optional representations: a null reference for a reference type `T`, and an absent `Nullable[T]` or `MAYBE[T]` for a value type or generic `T`.

`case` is also an expression. The last expression of each arm's body is the arm's value, and the `case` expression's value is the value of the arm that matched. A `case` expression needs one of these:

- an `else` arm
- arms that cover every value of the scrutinee's closed set: all of a union's variants, both `bool` values, every combination of a destructured tuple, and so on
- an expected type with a default value (a value type or `T?`), when the scrutinee cannot be covered. In this case the `case` gives `default(T)` when no arm matches, and the compiler reports a `case-needs-else` warning.

```ghul
let label = case status
when 200 then "ok"
when 500, 501, 502 then "server error"
else "other"
esac;
```

A `when` arm can have a pattern instead of a list of expressions. The patterns are the same as in `if let`:

- `when v: T then` tests the type `T`. When it matches, `v` holds the narrowed value.
- `when (a, b) then` destructures a tuple scrutinee into named variables. A type after the pattern tests the value: `when (c, d): (CAT, DOG) then` matches when the first value is a `CAT` and the second a `DOG`, and so does `when (c: CAT, d: DOG) then`. `_` discards an element. A literal leaf, as in `when (1, label) then` or `when (Color.RED, label) then`, tests that position for equality. A leaf marked with `~`, as in `when (~expected, label) then` or `when (~Below(0.0), label) then`, tests the position against that value, with `~` or `=~`, and doesn't declare a variable.
- `when _: T then` tests the type only, and doesn't declare a variable.

Pattern arms follow the same refutability rules as `if let`. An optional scrutinee gives the pattern its unwrapped value. A value-type pattern on a plain value-type scrutinee doesn't have anything to test. It is an error, reported once, and the pattern's variables get the error type:

```ghul
case animal
when null then
    write_line("nothing");
when c: CAT then
    c.meow();
when d: DOG then
    d.bark();
else
    write_line("just an animal: {animal!.name}");
esac
```

A bare identifier without a `:` or `(...)` is an expression. `when v then` tests equality with the value of the variable `v` that is in scope. It does not declare a new local. A pattern that declares a variable must have a `:` or parentheses.

A pattern arm can have a trailing `/\` guard. The guard runs after the pattern matches. The pattern's variables are in scope in the guard and in the arm body:

```ghul
case s
when c: CIRCLE /\ c.radius > 3 then
    write_line("big circle {c.radius}");
when c: CIRCLE then
    write_line("small circle {c.radius}");
when q: SQUARE then
    write_line("square {q.side}");
esac
```

When a guard fails, control goes to the next arm, exactly as when the pattern does not match. An arm with a guard never counts towards exhaustiveness, because it can fail even when its pattern matches. So the compiler still reports `non-exhaustive-case` for a variant that only guarded arms match.

An arm narrows in the same way as `if let`. `when v: T` narrows the scrutinee to `T` inside the arm body. A test in a guard, such as a `?` presence test or an `isa`, also narrows inside the body. Narrowing in an arm is local to that arm. Narrowing from one arm doesn't apply in another arm, or after the `case`.

A pattern arm can list several patterns, separated by commas, and matches when any of them matches. The patterns are tried in order, and the body runs for the first one that matches:

```ghul
let edges = case s
when _: SQUARE, _: TRIANGLE then "straight"
when _: CIRCLE then "round"
esac;

let position = case point
when (0, n) /\ n != 0, (n, 0) /\ n != 0 then "on an axis at {n}"
when (0, 0) then "origin"
else "elsewhere"
esac;
```

- Every pattern in the arm declares the same variables, each with the same type in every pattern. `_` doesn't declare a variable, so discards can differ. A variable that one pattern declares and another does not is an error, and so is a variable with a different type in a later pattern.
- A `/\` guard belongs to the pattern it follows, as each clause of an `if let` has its own guard. A pattern matches only when its guard also succeeds, and when it does not, the next pattern is tried, then the next arm. So `when a, b /\ g then` matches `a`, or `b` when `g` holds. To guard the whole arm, write the guard after each pattern.
- An arm's patterns count towards exhaustiveness as separate arms would, so the first `case` above doesn't need an `else`. A guarded pattern doesn't count towards exhaustiveness, but the arm's other patterns still count. If the arms and patterns before a pattern already match every value it can match, the compiler reports the `redundant-case-alternative` warning for that pattern.
- Each pattern narrows the scrutinee in its own guard, as an arm does. In the body, the scrutinee is narrowed only as far as every pattern narrows it: after `when _: SQUARE, _: TRIANGLE`, the scrutinee isn't narrowed to either variant.
- An arm's entries are all patterns or all values. A value listed among patterns, such as `when (0, _), 5 then`, is an error.
- A list of tuple values is a list of patterns with literal leaves: `when (1, 2), (3, 4) then`.

### sequence patterns

A pattern in square brackets matches a `T[]` (which includes an array) or a lazy sequence (see below) by its length. It assigns the elements to the pattern's variables by position. It is accepted anywhere a destructure pattern is: `let`, `if let` and `while let`, a `case` arm's `when`, a `for` loop variable, a formal argument, and the left side of an assignment.

```ghul
let [a, b] = pair;                  // exactly two elements
let [first, ..rest] = items;        // one or more: `rest` is the remainder
[x, y] = [y, x];                    // assignment, here swapping two variables

if let [head, ..tail] = items then
    write_line("{head} then {tail.count} more");
fi

describe(xs: int[]) -> string =>
    case xs
    when [] then "empty"
    when [x] then "one: {x}"
    when [x, ..more] then "{x} and {more.count} more"
    esac
```

`..name` as the last element puts everything after the leading elements in `name`. The rest is a `T[]` view onto the source, not a copy, so a later change to a mutable source shows through it. A bare `..` or `.._` matches the remainder without assigning it to a variable. Leading elements can be any pattern, including nested patterns and `_` discards. Only a final rest element is supported, and at most one.

Without a rest element the pattern needs exactly that many elements; with one, at least that many. If the pattern is refutable (`if let`, `while let`, a `case` arm), a mismatch fails the match. Everywhere else it throws `Ghul.AssertFailedException`.

A sequence pattern also matches over a lazy sequence - anything that is an `Iterable[T]` but not a list or an array, such as a pipe or a generator's result. The match pulls elements from the sequence's iterator into locals, and every arm of the matching statement tests the elements of that one pull, so a single-pass source is read once however many arms test it. To tell "exactly this many" from "at least this many", an exact-length pattern reads one element past the elements it matches.

A rest element over a lazy sequence is a lazy sequence of its own: the elements the pull took past the ones the pattern matched, followed by what remained of the iterator. The first read continues the pull's iterator, so a source with side effects runs its matched elements once per match. Every later read takes a fresh iterator from the source and skips the matched elements, so it replays what the first read produced without holding any of it.

A sequence pattern treats a string as a lazy sequence of its chars, so `case word when [first, ..rest]` matches its first char and sets `rest` to a sequence of the remaining chars rather than a string.

A source that is its own iterator is driven through a copy, so a range matches without being consumed. In a `case`, the arms share one pull only for a pattern at the scrutinee itself; a lazy sequence pattern nested deeper in an arm, such as `when (1, [x, ..rest])` or `when [a, ..r]: MY_SEQ`, pulls on its own in each arm that reaches it. A `while let` over a lazy sequence re-reads its scrutinee on every test, as any `while let` does, so `while let [x, ..rest] = cur do cur = rest od` walks a sequence one element at a time.

A `case` over a list is checked for exhaustiveness: `[]` and `[x, ..rest]` together cover every list, and a missing length is reported, as in `missing [_, _, ..]`. A `case` over a lazy sequence is checked the same way.

`..` means a rest element only inside a sequence pattern; a rest element in a tuple pattern is an error. A sequence pattern can't be the parameter of a function literal: destructure the argument at the start of the body instead, as in `xs => (let [x, ..r] = xs in x)`.

### block expressions

A parenthesised block `(statement; ...; value)` runs a sequence of statements, and its value is the value of the last one. Use it in any position that accepts an expression: a `let` initializer, a function argument, a `=>` body, and so on.

```ghul
let x = (let y = 5; y * 2);                 // x = 10
let z = (let a = 3; let b = 4; a + b);      // z = 7
let n = (write_line("setup"); 42);          // n = 42

let box = BOX();
let m = (box.v = 7; box.v * 2);             // assignment statement, then the value
```

The compiler decides whether a parenthesised group is a block, a tuple, a parenthesised expression or a function literal's parameter list:

- The group is a block from its first top-level `;`.
- The group is a block from its first token if that token can only start a statement (`let`, `try`, `return`, ...).
- A group that starts with a compound statement (`if`, `case`, `for`, `while`, `do`) is a block when the token after the compound statement cannot continue an expression. So `(for x in xs do f(x) od 0)` is a block whose tail is `0`, without a `;`.
- An operator after the compound statement, on the same line, is the exception. An operator can continue an expression, so the group stays an expression, and the compound statement is the operator's left operand. `(if c then 2 else 5 fi - 1)` is 1 when `c` is true.
- This exception applies only on the same line. A compound statement ends its line, so an operator at the start of the next line starts a new statement. `(if c then 2 else 5 fi` / `-1)` is a block whose tail is `-1`, without a `;`.
- Otherwise the group is a tuple, a parenthesised expression or a function literal's parameter list.

So `(a = f(x), b = g(y))` constructs a named tuple, and `(a = f(x); b = g(y); a + b)` runs two assignments and gives their sum. The `,` or `;` is the only difference, and the elements can be any expressions in both. A statement that already has an expression form keeps that form. `(let x = 5 in x * 2)` is the `let ... in` expression. `(let x = 5; x * 2)` is a block with a `let` statement and a tail.

A block is also a block for disposal. A `use` or `let use` in a block disposes its value when the block ends, before the block's value is used (see [language details](docs/details.md#variables)).

A common use of a block is to turn a loop into an expression. The loop body updates a `mut` accumulator, and the tail returns the result:

```ghul
let sum_1_to_5 = (
    let acc mut = 0;
    for i in 1..6 do
        acc = acc + i;
    od;
    acc
);
```

If the last statement doesn't have a value (a `let`, `for`, `while`, `assert`, ...), the block is void. A void block is valid wherever a void value is valid: as an expression statement, or as the `=>` body of a void function. A position that requires a value (a typed `let` initializer, a function argument, the `=>` body of a function that returns a value) requires a last statement that produces a value. The exception is a body where every reachable path diverges, through `return`, `throw`, or an inner `if`, `case` or `try` that diverges. The last statement is then unreachable, and the block's value comes from the points where it diverges.

`return E` inside a block used as an expression exits the **block**, not the enclosing function. The block's value is the least upper bound of the values of every `return E` in the block and of the tail, if there is one. So an early `return` can exit the block with a value, while another path reaches the tail. A `null` among these values makes the result optional, and does not count as a type:

- The least upper bound of the other values becomes optional. `(let s = f(); return s; null)` with a `string` return is `string?`.
- When every value is `null`, the block has the type that the context expects.
- When every value is `null` and the context doesn't expect a type, the block is an error: `all 'val'-block contributions are 'null'`.

Nested blocks follow the innermost rule. A `return` in an inner block exits only the inner block, and the outer block continues.

A block can be the *whole* body of an expression-bodied function, method or function literal (the `=> body`). The innermost rule still applies, so a `return` inside the body exits the block. The block's value is then the function's value, so the behaviour is the same as an `is ... si` body. `try`, `catch` and `finally` work as in any function body, including a `return` inside a `try`: the `finally` runs before the value is returned. A body in which every reachable path returns doesn't need a separate tail:

```ghul
sign_label(n: int) -> string => (
    if n < 0 then
        return "neg";
    fi;
    if n == 0 then
        return "zero";
    fi;
    "pos"
);

divide_or_default(n: int, d: int) -> int => (
    try
        return n / d;
    catch e: Ghul.DivideByZeroException
        return 0;
    finally
        log("done");
    yrt
);
```

A bare `return;`, without a value, is valid in a void block, as in a void function. It exits the block early. In a block that requires a value, it is an error.

`val ... lav` is the old spelling of the same construct. `val statement; ...; value lav` and `(statement; ...; value)` are interchangeable everywhere. `val ... lav` will be removed, so write the parenthesised form.

### exceptions

`throw` raises an exception. An exception must derive from `Ghul.Exception`. Code handles exceptions with `try` ... `yrt`, which has `catch` clauses and an optional `finally` clause. A `catch` names an exception variable and a type. It handles that type and any subtype. `finally` always runs, including before a `return` leaves the `try`:

```ghul
try
    risky_operation();
catch e: FileNotFoundException
    write_line("not found: {e.message}");
catch e: IOException
    write_line("io error: {e.message}");
finally
    cleanup();
yrt
```

You can leave a `finally` early with `return`, `break` or `continue`, or with a failed `!` that returns its error. What happens depends on what was in progress when the `finally` started:

- A `return`, `break` or `continue` in progress is replaced. For example, a `return 2` in the `finally` replaces a `return 1` in the `try`.
- An exception in progress is not replaced. It continues after the `finally`.

If the `finally` runs to its end, what was in progress continues. If there are more enclosing `finally` clauses, each of them runs too.

`throw` can also be the whole body of an expression-bodied function, property or indexer. Use this for a placeholder for code that is not written yet:

```ghul
not_done() -> int => throw Ghul.Exception("not implemented");
```

Such a body always diverges, so it is valid for any declared return type: explicit, generic or void. An inferred return type becomes void.

### assert and return

`assert` checks a condition, and throws if the condition is false. The `else` clause is optional. Without it, the exception message contains the source location and the text of the condition.

```ghul
assert index >= 0;
assert index < array.count else "index out of range";
```

A string after `else` gets the source location as a prefix, and is thrown in a `Ghul.AssertFailedException`. A `Ghul.Exception` value after `else` is thrown unchanged. Anything else after `else` is a compile error.

When the condition is a comparison (`=~`, `!~`, `==`, `!=`, `<`, `<=`, `>`, `>=`) or a call, the message also gives the values it compared: `index >= 0 (left: -1, right: 0)` for a comparison, `contains(xs, 3) (arguments: [1, 2], 3)` for a call. Each value is written as `inspect` writes it, with a string or a character quoted, after the condition's text or after the `else` string. Each operand is evaluated once, before the condition is tested. A condition of any other form, and an assert in a generator or asynchronous body, gives the condition's text alone.

In an expression, `assert cond else "msg" in expr` checks a condition before an expression. It works like `let X in expr`: if the assert fails it throws, and if it passes the value is the inner expression. The condition's narrowing applies in the inner expression, so the inner expression can use the checked value directly:

```ghul
lookup(key: string?) -> int =>
    assert key? else "key is null" in
    table[key];
```

`return value;` returns a value from a function with a block body. `return;` returns from a void function.

### asynchronous code

A function is asynchronous when its declared return type is `Concurrency.Future[T]` (the .NET `Task<T>`) or `Concurrency.Future` (the non-generic `Task`). Inside an asynchronous function, `await e` is an expression. It waits for the task `e` to complete, and its value is the task's result. So `let x = await e;` initializes `x` to the result, and the function then continues:

```ghul
compute() -> Concurrency.Future[int] is
    let a = await double_async(10);
    let b = await add_async(a, 1);
    return b;
si
```

The code reads from top to bottom, although execution suspends at each `await`. `await e;` as a statement waits for the task to complete, and discards any result.

`await` takes the whole member-access and call chain after it, but a `!` or `?` that ends the chain applies to the awaited value. So `await f()!` is `(await f())!`: it unwraps the result. `await a().b()!` awaits `a().b()` and unwraps the result. A `!` or `?` followed by a member access, call or index stays inside the chain, as in `await f()!.g()`. To unwrap an optional task before awaiting it, put the unwrap in parentheses: `await (f()!)`.

A function declared `-> Concurrency.Future[T]` can `return` a bare `T`. The compiler gives the value to the completed task. When the body doesn't suspend, the compiler wraps the value as `Concurrency.Future.from_result(...)`. The function can also `return` a task, or any other awaitable value, whose result is a `T`:

- When the body does not `await`, the caller receives that task.
- When the body does `await`, the caller already has the function's own task, and the returned task can only complete it. So the compiler awaits the returned task and uses its result. `return t` and `return await t` then do the same thing.

In the same way, a void body can return a task whose `await` doesn't give a value.

In a body that does `await`, a `return` expects a `T`, as it would in a function declared `-> T`. So `return Result.OK(n)` in a function declared `-> Concurrency.Future[Result[int, Failure]]` constructs a `Result[int, Failure]`. In a body that does not `await`, a `return` expects the `Concurrency.Future[T]` itself, since it can return a task. If a returned value isn't that task or a `T`, the compiler builds it as a `T` instead. So `return Result.OK(n)` constructs a `Result[int, Failure]` there too, and the Future completes with it. That happens for the value of the `return` itself, not for each branch of an `if` or `case` it returns. So write a `return` in each branch, or store the value in a local of type `T` and return that, as in `let r: Result[int, Failure] = if ok then Result.OK(n) else Result.ERROR(error) fi`.

A program can start asynchronously. Top-level statements can `await`: they then run as an asynchronous function returning a `Concurrency.Future`, and the program runs it to completion before it ends. An `entry` function declared `-> Concurrency.Future` or `-> Concurrency.Future[int]` runs in the same way, and the `int` is the exit status. An exception that escapes ends the program as an unhandled exception, as it does without an `await`. The statements of a REPL or session cell cannot `await`, because the session runs a cell and takes its value synchronously; `Concurrency.run(() => ...)` runs asynchronous code to completion there. A program ends when its entry finishes: its last top-level statement, or the future its `entry` returns. Detached futures, queued work and threads still running then are abandoned, on every target. To wait for one, `await` or `join` it before the entry finishes.

```ghul
use IO.Std.write_line

fetch(n: int) -> Concurrency.Future[int] is
    await Concurrency.sleep(10)
    return n * 2
si

write_line("start")
write_line("got {await fetch(21)}")
```

*More detail on this section: [asynchronous code](docs/async.md#asynchronous-code).*

### threads

`Concurrency` starts threads on the `dotnet` and `native` targets. `start(body)` runs `body` on a new thread, with an 8 MB stack or the size in bytes passed as a second argument, and gives a `Thread[T]`, or a `Thread` for a body that doesn't give a value. `join()` waits for the thread to finish and gives what the body gave, or throws what it threw, each time it is called. `AtomicInt`, `AtomicLong`, `AtomicBool` and `Atomic[T]` (for a reference) have `load`, `store`, `exchange` and `compare_exchange(expected, replacement)`, and the integer ones have `add` and `increment`, which give the new value. Each atomic operation is indivisible: no other thread sees it half done, and it doesn't take a lock.

Each thread runs its asynchronous code on an event loop of its own: work queued on the loop runs one piece at a time, and code that awaits carries on on the thread that awaited. `run(body)` runs the asynchronous `body` on the calling thread's loop until the `Concurrency.Future` it gives completes, then gives the future's result or throws what it threw; if you call `run` from code that the same loop is running, it throws an `InvalidOperationException`. `sleep(milliseconds)` gives a future that completes once that time has passed, and `pause()` one that completes once the loop has run the work already queued on it. `start(body)` with an asynchronous body runs it on a new thread's own loop and gives a `Concurrency.Future` for its result. `Concurrency.Future.run(function)` starts `function` at once on another thread on the .NET and native targets, and gives a future for its result. On wasm, which has one thread, `function` is queued and runs when the thread next waits. Any thread can complete a future, through a `Concurrency.Completer` or by finishing the function that gives it, and the code awaiting the future resumes on its own thread.

An asynchronous function can also `await` a `Thread`: the `await` gives what the body gave, or throws what it threw, once the thread finishes.

`Mutex`, `Semaphore` and `Channel[T]` are safe to share between threads, and each has a form to await and a form that blocks. `Mutex` is a lock that one holder has at a time: `acquire()` gives a future that completes once the caller holds it, `release()` hands it on, and `try_lock()` takes it only if it is free; `lock()`, `unlock()` and `hold(body)` block the thread instead. `hold(body)` runs `body` while holding the lock, and releases the lock however `body` ends. It is not reentrant: a thread that locks it again gets `InvalidOperationException`. `Semaphore(permits)` has `available`, `acquire()`, `try_acquire()`, `release()` and the blocking `lock()`. `Channel[T]` has `send(value)`, which never waits, `receive()`, which gives a future for the next value, and the blocking `take()`.

```ghul
use Concurrency

let hits = AtomicInt(0)
let workers = [start(() => hits.increment()) for _ in 0..4]

for w in workers do
    w.join()
od

write_line("{hits.load()}")   // 4
```

A program that changes a value while another thread reads or changes it, without anything ordering the two, has a bug, and what either thread then sees is not defined. `join`, a `Mutex`, and the atomics order memory: what a thread wrote before its body ended is seen after `join` gives, what one thread wrote while holding a `Mutex` is seen by the next thread to take it, and the atomic operations are sequentially consistent, so every thread sees them in one order. Collections, pipes, a `memo` cache, the coroutine scheduler and the prime functions' sieve are not safe to use from more than one thread at a time; to share one, use it only while holding a `Mutex`. A static constructor runs once, however many threads reach the type together, and they all see what it set up. The state the library keeps out of the program's sight, such as what an interpolation is rendering and the task scheduler, is kept for each thread or locked, so ordinary code on one thread doesn't pay any cost for threads. The `wasm` target runs one thread. There, `Concurrency` has the event loop, `run`, `sleep` and `pause`, and the awaited forms of `Mutex`, `Semaphore` and `Channel`. `start` takes only an asynchronous body, which it runs on the calling thread's loop. There, `Concurrency` doesn't have `Thread`, a blocking form or the atomics.

*More detail on this section: [threads on the native target](docs/targets.md#threads).*

### network connections

`Net` opens TCP connections on the `dotnet` and `native` targets, and on `wasm` under Node. In a browser every operation fails with `IO.Error.UNSUPPORTED`, because a program there can't open a connection. Each operation gives a `Concurrency.Future` of a `Result`, so a failure that a program is expected to handle, such as a refused connection, is an `IO.Error`. Every `IO`, `Net` and `Process` operation fails with this type. Its variants are `NOT_FOUND`, `REFUSED`, `UNREACHABLE`, `TIMED_OUT`, `ADDRESS_IN_USE`, `PERMISSION_DENIED`, `BROKEN`, `CLOSED`, `LINE_TOO_LONG`, `TIME_LIMIT`, `UNSUPPORTED` and `OTHER`. An operation on a listener or connection that the program has closed fails with `CLOSED`, and so does one that was waiting when it closed, so a server can stop accepting cleanly. If the program has a bug, such as starting a second receive while one is waiting, the operation throws instead.

- `Net.resolve(host)` gives the addresses a name looks up to. An `Address` is version 4 or version 6 (`is_v6`); `Address.parse(text)` reads one written out, and `Address.LOOPBACK`, `LOOPBACK_V6`, `ANY` and `ANY_V6` are the usual ones. An `Endpoint(address, port)` is one end of a connection.
- `Tcp.connect(host, port)` tries each address `host` looks up to in turn; `Tcp.connect(endpoint)` connects to one endpoint.
- `Tcp.listen(port)` listens on every interface, on version 4, and also on version 6 if the system has version 6; `Tcp.listen(endpoint)` listens at one address. Port 0 lets the system choose, and the listener's `endpoint` has the port it chose. `accept()` gives the next connection a peer makes, and `close()` stops listening.
- A `Connection` has `local` and `remote` endpoints. `receive_line()` gives the next line, without its line break, and null once the peer has finished sending; if a line is longer than 1 MiB, or longer than `max_length` for `receive_line(max_length)`, the read fails with `LINE_TOO_LONG` and the line stays in `input`. `receive()` and `receive_bytes(count)` read bytes. `send(text)`, `send(bytes)` and `send_line(text)` send, `close_sending()` tells the peer nothing more is coming, and `close()` ends the connection. One receive and one send can be waiting at a time. Text is sent and received as UTF-8, and a line ends at a line feed. A carriage return before the line feed is dropped.

A `Connection` reads into and writes from two `IO.Bytes` buffers, its `input` and `output`. An `IO.Bytes` is a buffer read from the front and written to the back, with `put`, `put_line`, `take(count)`, `take_line()`, `line_length()`, `take_text()` and `index_of(value)`. It never waits and never touches the network, so it works on every target, and you can test code that parses a protocol over one without a connection.

`Concurrency.detach(future)`, on every target, lets a future go on without anything waiting for it. A server uses it to serve each connection while it accepts the next. A failure in a detached future, or an `IO.Error` that it gives, is written to standard error.

```ghul
use default
use Net

echo(connection: Tcp.Connection) -> Concurrency.Future is
    use connection

    while let line = await connection.receive_line()! do
        await connection.send_line(line)!
    od
si

let listener = use await Tcp.listen(Endpoint(Address.LOOPBACK, 0))!
let accepting = listener.accept()

let client = use await Tcp.connect(listener.endpoint)!
let connection = await accepting!

Concurrency.detach(echo(connection))

await client.send_line("hello")!
write_line("{await client.receive_line()!}")   // hello
```

To give asynchronous code a time limit, use `Concurrency.timeout(milliseconds, body)`. To cancel it yourself, run it in a `Concurrency.Scope`. See [time limits and cancellation](docs/async.md#time-limits-and-cancellation).

### signals and processor time

`Process.next_signal(signal)` waits for a signal sent to the program: `INTERRUPT`, which Ctrl-C sends at a terminal, `TERMINATE` or `HANG_UP`. It gives a `Concurrency.Future` of a `Result`, whose value is the signal. From the first call for a signal, that signal no longer ends the program. If one arrives while no call is waiting, the next call returns it straight away.

```ghul
use default
use Process.Signal

tick() -> Concurrency.Future is
    do
        write_line("working")
        await Concurrency.sleep(1000)
    od
si

Concurrency.detach(tick())

await Process.next_signal(Signal.INTERRUPT)!
write_line("stopping")
```

On the `wasm` target, you need Node 24 or later to handle signals, and a signal arrives only while the program is waiting for something. In a browser, `next_signal` fails with `IO.Error.UNSUPPORTED`. To send a signal to your own program, get its process number from `Process.id()`.

`Process.processor_time()` is the processor time the program has used so far, over all its threads, as a `Time.TimeSpan`. Subtract two readings to time a piece of work without counting the time the program spent waiting.

You need `ghul.runtime` 63.12 or later for `next_signal`, `id` and `processor_time`.

### generators

A function that returns `T{}` (an `Iterable[T]`) and contains `yield` is a *generator*. Each `yield` gives the next element to the consumer and suspends the function. The function resumes at the same point when the consumer asks for another element. The generator produces its elements lazily, so it can produce an unbounded sequence.

```ghul
counting(limit: int) -> int{} is
    let i mut = 0;
    while i < limit do
        yield i;
        i = i + 1;
    od
si

for n in counting(4) do
    write_line("{n}");
od

let evens = counting(6) |> filter(x => x % 2 == 0);
```

The pipe combinators chain onto a generator's result with `|>`. Each read of the result runs the body from the beginning, with the arguments of the original call. Two reads in progress at the same time are independent. The first read from the thread that called the generator runs the body in place. Every other read runs a new copy of the body.

`yield in E` yields each element of `E` in turn. `E` is anything a `for` loop can iterate: a pipe, an array, a list or an iterator. The generator takes the elements of `E` one at a time, as the consumer asks for them, exactly as a hand-written loop would. This makes `yield in` the usual form for a recursive generator:

```ghul
preorder[T](tree: Tree[T]) -> T{} is
    if let (value, left, right): Tree.NODE = tree then
        yield value;
        yield in preorder(left);
        yield in preorder(right);
    fi
si
```

The element type of `E` must be assignable to the generator's element type. A value that cannot be iterated is an error, in the same way as a `for` over it.

A bare `return` ends the sequence early, exactly as reaching the end of the body does. It doesn't have a value: the declared `Pipe[T]` describes the sequence that the generator produces, and a `return` in the body returns nothing.

A function literal whose body contains `yield` is also a generator. It captures variables as any function literal does: it reads a `let` as the value was when the literal was constructed, and shares a `let mut`. Each read of its result runs the body again, and reads the captured variables again. Its element type comes from the first of these that applies:

1. its declared return type
2. the slot it is assigned to, when that slot expects a `Pipe[T]`, `Iterable[T]` or `Iterator[T]`
3. the join of the types its `yield`s produce, as a function's return type is the join of its `return`s: yields of a `Cat` and a `Dog` give `Animal`, and yields that don't share any type except `object` give `object`

If none of these decides a generator literal's element type, the literal is an error. A nested named function that yields is also a generator literal. It refers to itself by name for `yield in`:

```ghul
let evens = (limit: int) is
    let n mut = 0

    while n < limit do
        yield n
        n = n + 2
    od
si

walk(t: Tree) -> Pipe[int] is
    if let (left, value, right): Tree.NODE = t then
        yield in walk(left)
        yield value
        yield in walk(right)
    fi
si
```

An `=>` body can be a generator too. A `yield` inside a parenthesized block that is the whole body yields from the function, and a `yield` inside a block within an `is` body yields from the enclosing generator. The body's value, if it has one, is discarded, as the value of an `is` body's last statement is:

```ghul
pair() -> int{} => (
    yield 1
    yield 2
)
```

A generator's return type must be `T{}`, `Iterator[T]` or `Ghul.Pipes.Pipe[T]`. `yield` in a function with any other return type is an error. You can read a generator that returns an `Iterator[T]` only once: the read uses the iterator that the generator returns. A function cannot be both a generator and asynchronous. As with `await`, `yield` is not yet supported inside a `catch` or `finally` handler.

## collections and pipes

See <https://ghul.dev/functional-programming.html>.

The collection types are:

- `Collections.Iterable[T]`, written `T{}`: any sequence (the .NET `IEnumerable<T>`)
- `Collections.List[T]`, written `T[]`: the read-only list trait (the .NET `IReadOnlyList<T>`)
- `Collections.LIST[T]`: the mutable list
- `MAP` and `Map`: the mutable dictionary and its read-only trait, named in the same way as `LIST` and `List`
- `SET`: the mutable hash set. `Set` (the .NET `IReadOnlySet<T>`) is its read-only trait, and `MutableSet` (`ISet<T>`) is its mutable trait.
- `STACK`, `QUEUE`, `PriorityQueue` and `LINKED_LIST`: the mutable stack, queue, priority queue and linked list
- `MutableList`, `MutableMap`, `Bag` and `MutableBag`

ghūl doesn't have a map literal syntax. To write a map with fixed contents, write a list literal of key and value pairs, and build the map from it with `MAP()`. The constructor throws if a key appears twice:

```ghul
let scores = [("alice", 1), ("bob", 2)] |> MAP();
let total = scores["alice"];
```

`m[key]` throws if the map doesn't have the key. To read a key that may be missing, write `m[?key]`. Its type is the optional of the map's value type, and it is absent if the map doesn't have the key:

```ghul
let carol = scores[?"carol"] ?? 0;      // 0

if let bob = scores[?"bob"] then
    write_line("bob scored {bob}");
fi

scores["carol"] = (scores[?"carol"] ?? 0) + 1;
```

`[?` reads any type with an indexer and a matching `try_get_value`, including the map types in .NET libraries, and calls `try_get_value` once. If the map's values are themselves optional, a stored `null` is present and a missing key is absent. `m[?key]` only reads: `m[?key] = v` is an error.

`xs[?i]` reads a list, an array, a `VECTOR` or a string in the same way, and is absent if `i` is negative or not less than the length:

```ghul
let primes = [2, 3, 5];
let third = primes[?2];                 // 5
let tenth = primes[?9];                 // absent
```

`[?` works on any type with an `int` indexer and a `count` or `length`. `m[key]?` is different: it reads the key, throws if the key is missing, and tests whether the value is present.

To compute a map from a sequence, give `collect_map` a key function and a value function: `words |> collect_map(w => w, w => w.length)`. To create a map that starts empty and is filled later, construct it without arguments: `MAP()`. The compiler takes its types from how the map is used.

To turn a sequence into a collection, construct the collection from the sequence. `ARRAY(p)`, `LIST(p)` and `SET(p)` take any sequence. `MAP(p)` takes a sequence of key and value pairs, and throws on a repeated key, as `collect_map` does. The element types come from the sequence, so a constructor can end a `|>` chain. `_(p)` constructs the collection type that the context expects:

```ghul
let names = people |> map(p => p.name) |> ARRAY();
let by_name = MAP(people |> map(p => (p.name, p)));
let seen: SET[string] = _(names);
```

To turn a sequence into text, construct a `string` from it. `string(p)` converts each element as `join` does, without anything between the elements. `string(p, separator)` puts `separator` between each pair of elements. So `word |> reverse() |> string()` is the word reversed, `[1, 2, 3] |> string()` is `123`, and `names |> string(", ")` is the names separated by commas. `$` and interpolation still write a sequence as its elements in brackets.

The sequence combinators are global functions in `Ghul.Pipes`. Each one takes the sequence as its first argument, so the thread-first operator `|>` chains them. ghūl has the usual set of combinators, similar to LINQ. Combinators don't change their source. The combinators are of two kinds:

- lazy stages, which return a new sequence: `map`, `filter`, `flat_map`, `skip`, `take`, `cat`, `index`, `zip`, `sort`
- terminals, which read the sequence and produce a value: `reduce`, `sum`, `product`, `list`, `count`, `find`, `find_map`, `first`, `only`, `any`, `all`, `each`, `join`, `append_to`

A collection is built from a sequence by its constructor, which takes the sequence as its argument and so stands at the end of a pipe: `p |> ARRAY()` builds an array now, `p |> LIST()` a mutable `LIST`, `p |> SET()` a `SET`, `p |> MAP()` a `MAP` from key and value pairs, and `string(p, separator)` is `join`. `list()` is the terminal for a read-only list: its result is a `T[]` filled from the sequence as it is read, so a source that never ends doesn't need a limit. Written without arguments, `collect`, `collect_mutable`, `collect_set`, `collect_map` and `collect_mutable_map` are older names for the constructors and are deprecated. `collect_map` with a key function and a value function stays, because the constructors don't take them.

`++` joins two sequences, as `cat` does: `[1, 2] ++ [3] ++ [4, 5]` is the elements 1 to 5 in order. It reads each operand lazily and has the same precedence as `+`. Both operands are sequences, so put a single element in an array literal: `[x] ++ xs`.

`|`, `&` and `--` are the set operators over two sequences: `xs | ys` is their union, `xs & ys` their intersection, and `xs -- ys` the elements of `xs` not in `ys`. Each gives every element once, in the order the elements first appear, left operand first, and reads its operands lazily. `intersect` and `except` are the function forms. On integers, `bigint` and flags enums, `|` and `&` keep their bitwise meaning. `|` and `&` share one precedence level, tighter than a range's, so `(1::3) | (2::5)` needs its parentheses and `xs & ys | zs` is `(xs & ys) | zs`; `--` has the precedence of `++`.

```ghul
let numbers = [1, 2, 3, 4, 5];
let evens = numbers |> filter(x => x % 2 == 0);
let doubled = numbers |> map(x => x * 2);
let total = numbers |> sum();                       // 15
let folded = numbers |> reduce(1, (acc, x) => acc * x);
let odd = numbers |> count(x => x % 2 == 1);        // 3, the elements the predicate accepts
```

`sum` and `product` add or multiply a sequence of any numeric type. They take the element type from the sequence, so they don't need a seed. The sum of an empty sequence is `0`, and the product of an empty sequence is `1`, because addition and multiplication each have an identity value. `min` and `max` are different: they return a `MAYBE[T]`, because an empty sequence doesn't have a least or greatest element.

Every read of a pipe starts from the beginning. Two reads in progress at the same time are independent. This is true for every kind of read: `for`, a combinator, a terminal or interpolation. So:

- Two `for x in p` loops each read every element.
- A read that stops part of the way through doesn't affect the next read.
- `p |> count()` followed by `p |> only()` reads the whole sequence both times.
- `p |> take(2)` gives the first two elements every time it is read. Use `skip` to read later elements.

The combinators return `T{}`. Each read of a combinator's result reads its source again from the beginning. A terminal does not dispose the iterator it reads, and neither does a `for` loop, whether or not it reads to the end (see below). Disposing a generator's iterator ends its stream. If the generator is suspended at a `yield`, `dispose()` first disposes the iterator that an active `yield in` reads, then runs the `finally` clauses and `use` disposals around that `yield`, innermost first. A generator that hasn't started, or has already ended, doesn't run anything. After `dispose()`, `move_next()` returns false, and a second `dispose()` doesn't do anything. `memo` reads its source once. Every read of a `memo` result replays the cached elements, and asks the source for more elements only after the end of the cache.

A `for` loop does not dispose the sequence it iterates. To read a file, open a reader and hold it with `use`. `lines()` and `chars()` read a `TextReader`, and `bytes()` and `chunks(n)` read a `Stream`:

```ghul
for line in use IO.File.open_text(path) |> lines() do
    if line.starts_with(wanted) then
        return line
    fi
od

let total = use IO.File.open_text(path) |> lines() |> map(l => int.parse(l)) |> sum()
```

A `use` in a loop's source is disposed when the loop ends, however it ends, so the `for` above closes the file as it leaves the loop. Anywhere else, `use` disposes the reader when the enclosing block ends, on every way out of the block, including an exception. A parenthesised block is a block, so it closes the reader as soon as its value is computed: `(let use reader = IO.File.open_text(path); reader |> lines() |> first())`. The adaptors borrow the reader: reading a pipe made by one never disposes the reader, and a second read carries on from where the first stopped, as `cursor` does. So you can read a header and the lines after it with two pipes over one reader. If you read a reader again after a loop, hold it with `let use` before the loop. Don't use a `use` in the loop's source, because that closes the reader when the loop ends. `write_lines(writer)` writes each element and a line break to a `TextWriter`, then flushes it, and leaves it open: `(let use writer = IO.File.create_text(path); lines |> write_lines(writer))`.

A reader or stream made in the call that reads it, without a `use`, is never disposed, and the compiler reports the `undisposed-source` warning for it. A pipe over a `use`d reader that leaves its block, by a `return`, an expression body or a `yield`, is read after the reader is closed and throws. The compiler reports the `use-escapes` warning for it.

Few sequences hold a resource themselves: .NET's `File.read_lines` and directory enumeration, a database reader, a PLINQ query, and a .NET iterator written with a `using`. To dispose one, take its iterator with `use`: `for line in use IO.File.read_lines(path).iterator do ... od`.

`next` reads one element from an iterator. It advances the iterator and returns the element it reaches, or the absent value at the end. So `next` works as the condition of a `while let` loop: `while let cat: CAT = animals |> next() do ... od` runs until the iterator ends, or until it gives an element that is not a `CAT`.

A pipe can also start from a value instead of a collection:

- `repeat(value)` yields `value` without end.
- `repeat(value, count)` yields `value` `count` times.
- `from(start)` counts up from `start` without end.
- `from(start, step)` counts up from `start` in steps of `step`.

To make a list of a given size, build a `LIST` from a bounded `repeat`:

```ghul
let seen = repeat(false, 100) |> LIST();                 // LIST[bool], a hundred of them
let squares = from(1) |> map(n => n * n) |> take(5);  // 1, 4, 9, 16, 25
```

For a table of fixed length that you assign to by index, `repeat(false) |> VECTOR(100)` builds one that doesn't have `add` or `remove` (see [types and literals](#types-and-literals)).

`Ghul.Pipes.stream(initial, advance)` builds a lazy sequence, which can be infinite. `advance` takes the current state and returns the next element and the next state as a tuple, or `null` to end the sequence: `stream(1, n => if n > 5 then null else (n, n + 1) fi)`. If the state is a tuple, `advance` can take its parts as separate parameters: `stream((0, 1), (a, b) => (a, (b, a + b)))`. `advance` must be pure, as `iterate`'s step must be: it is called lazily, only when an element is needed, and again each time the sequence is read. The compiler reports the `impure-function-argument` warning for an argument it cannot prove pure. `peek` is the stage for effects: its action need not be pure, and `peek` itself is not declared pure, because whatever reads its result runs the action. A `stream(...)` is an ordinary `Pipe[T]`, so you can chain the pipe combinators onto it with `|>`. See <https://ghul.dev/functional-programming.html#lazy-sequences>.

The thread-first operator `|>` calls a function with the left value as its first argument. `x |> f(a)` is `f(x, a)`, and `x |> f()` is `f(x)`. The compiler resolves the right-hand side exactly as an ordinary call. So it can be a free function, a method on an explicit receiver (`x |> box.combine(a)` is `box.combine(x, a)`), or a generic function whose type argument is inferred from the left value. Chains associate to the left, so `x |> f(a) |> g(b)` is `g(f(x, a), b)`. `|>` is a plain call. Its right-hand side must be a function call, or the name of a function whose name is an operator:

```ghul
double(x: int) -> int => x * 2;
add(x: int, y: int) -> int => x + y;

let a = 5 |> double();           // double(5) is 10
let b = 5 |> add(3);             // add(5, 3) is 8
let c = 5 |> double() |> add(1); // add(double(5), 1) is 11
```

`|>`, `&|>` and `||>` have their own precedence level, below range and above relational (see [operators](#operators)). So the left operand is everything on the left with higher precedence: `1 + 2 |> double()` is `double(1 + 2)`, and `0..n |> map(f)` maps the whole range. A comparison or a boolean operator is outside the chain. So `xs |> count() > 3` compares the count with 3, and `ready /\ xs |> any(p)` tests `ready` first.

A prefix operator applies to its operand before the chain. So `!xs |> any(p)` negates `xs`, not the result of `any`, and `await t |> f()` is `f(await t)`. `use` works in the same way. `use open(p) |> first()` disposes the value that `open(p)` returns. `use open(p).iterator` disposes the iterator, because member access has higher precedence than any prefix operator. To negate the result of the chain, put the chain in parentheses: `!(xs |> any(p))`.

The left value goes into the last call on the right-hand side. So `x |> box.combine(a)` is `box.combine(x, a)`, and `x |> BOX(1).combine(a)` is `BOX(1).combine(x, a)`. Member access, indexing, `!` and `?` after that call apply to the call's result, as after any call. So `xs |> LIST()[0]` is the first element, and `xs |> LIST().count` is the count. An operator after the call applies to the result of the whole chain, so `xs |> count() % 2` is `count(xs) % 2`.

You can omit the argument list only when the right-hand side is a function whose name is an operator, because the bare name doesn't have any other meaning. The left value is then the only argument. An argument list is also valid:

```ghul
$(o: object?) -> string => "<{o}>";

let d = 5 |> $;                  // $(5)
let e = 5 |> $();                // the same call, written out
```

Separate the operator name from `|>` with a space. The scanner reads a sequence of operator characters as one token, so `5 |>$` is one operator named `|>$`, not two operators.

The propagating thread-first operator `&|>` is `|>` with absence propagation, in the same way that `?.` is member access with absence propagation. The left value must be optional. When the left value is absent, `&|>` does not make the call, does not evaluate the argument expressions (as `?.` does not), and gives the absent value. When the left value is present, `&|>` passes its unwrapped value, exactly as `|>` passes a value. The result is always optional. A callee that returns a non-optional `U` gives `U?`, as `?.` does with a member's type. A void callee is not called when the value is absent:

```ghul
parse_port(s: string) -> int?;
clamp_port(n: int) -> int?;
label(n: int) -> string;

let port = text.trim() |> parse_port() &|> clamp_port() &|> label() ?? "closed";
```

`|>` and `&|>` can be mixed in one chain. A `|>` stage always runs. A `&|>` stage propagates absence. `&|>` works with every kind of optional, including an unconstrained `T?` in a generic. `&|>` has the same diagnostics as `?.`:

- A `&|>` whose left value is never optional is an error on a value type (`receiver is not optional`). On a reference type it is valid, as a defensive null test.
- When flow analysis has proved the left value present, the compiler reports a `redundant-coalesce` warning for the `&|>`.

Inside a generic, the callee receives the unwrapped `T`, and its result is the optional of whatever the callee returns.

On a union with a default variant (see [unions](#unions)), `&|>` passes the default variant's field instead. A value that holds another variant skips the call and is carried along unchanged. The result is the same union. When the default variant's field is declared as one of the union's type parameters, that parameter becomes the call's return type, so `parse(text) &|> double()` on a `Result[int, string]` gives a `Result[int, string]` and `parse(text) &|> label()` gives a `Result[string, string]`. When the field has a fixed type, the call must return that type. A call that returns the same union gives its own result, not one union inside another, so `&|>` also chains calls that can each fail. `?.` reads a member of the field in the same way. A value declared optional keeps the optional meaning wherever flow has narrowed it. A default variant that doesn't hold exactly one field, or whose field's type is built from the union's type parameters but isn't one of them, is the error `thread-default-variant-fields`, and a result that can't be formed is `thread-result-mismatch`. The compiler reports the `thread-passes-field` warning if another overload of the called function takes the union itself, since `&|>` passes the field and that overload is not called.

The thread-first operator `||>` is the mirror of `&|>` for the error side. The union must have a default variant and exactly one other variant, and that variant must hold exactly one field of its own. A value that holds the other variant passes that field to the call. A value that holds the default variant skips the call, including its argument expressions, and is carried along. A call that returns the same union gives its own result, so `||>` recovers: `load(path) ||> load_backup()` tries the backup only when the load fails. A call that returns anything else gives the new error, wrapped in the same variant. The result is the union with the error's type parameter replaced by the call's return type, so `parse(text) ||> to_app()` on a `Result[int, string]`, with `to_app` returning an `AppError`, gives a `Result[int, AppError]`. When the field has a fixed type, the call must return that type. The right-hand side can be a constructor: `parse(text) ||> AppError.BAD_INPUT()` wraps the error in a `BAD_INPUT`, and its type is `Result[int, AppError.BAD_INPUT]`.

`||>` converts an error and `!` leaves with it, so `r ||> X()!` converts and leaves in one step. The `!` applies to the whole chain, as an operator after the call does, so `parse(text) &|> validate() ||> AppError.BAD_INPUT()!` doesn't need parentheses. The converted error leaves as a failed `!` would: it is returned from a function that returns the same union, and thrown elsewhere. When the value holds the default variant, `||>` doesn't build a new value: the value is the field. If the converted error doesn't implement `Ghul.Error`, `||>` builds the converted union first, and the `!` then acts on that.

`||>` has its own diagnostics:

- On an optional, `||>` is an error (`thread-error-optional`): an optional doesn't have an error to pass on, and `??` gives the fallback.
- A left value that is not a union with a default variant is an error (`thread-error-not-union`), and so is a union that doesn't have exactly one other variant, or one whose other variant does not hold exactly one field (`thread-error-variants`).
- The compiler reports the `redundant-default-variant` and `default-variant-never-present` warnings if flow analysis has proved which variant the value holds, as it does for `&|>`.
- `|>`, `&|>` and `||>` are built in, and declaring one is an error.

A `|>`, `&|>` or `||>` at the end of a line continues the chain on the next line, and one at the start of a line continues the chain above it. Use this to wrap a long chain. Only a name can continue the chain this way. If the next line starts with anything else, the operator doesn't have a right-hand side, and the compiler reports that error. The compiler never reads the next statement as the call.

*More detail on this section: [language details](docs/details.md#collections-and-pipes).*

### list comprehensions

A list comprehension builds an array from one or more sources. You write it in square brackets: the element expression first, then one or more `for` clauses. Each `for` clause can be followed by `if` clauses:

```ghul
let squares = [x * x for x in 1::5]                  // [1, 4, 9, 16, 25]
let pairs = [(a, b) for a in 1::3 for b in a::3 if a != b]
let lengths = [name.length for name in names if name?]
```

A `for` clause reads its source as a `for` loop does. So any value a loop can iterate is a valid source, and the clause's variable can be destructured (`for (key, value) in map`). Each clause can use the variables of the clauses before it. The element expression can use all the variables. An `if` clause keeps only the elements for which its condition is true, and narrows what it tests. So `name.length` above has `name` as a `string`. Clauses don't need a separator, so a long comprehension can span several lines.

The result is an array of the element's type, or of the type that the context expects: `let objects: ARRAY[object] = [x for x in ints]`. The `: ARRAY[T]` annotation of an array literal also works on a comprehension. The closing bracket ends the comprehension, so you can use pipes on either side of it: `[x for x in xs |> filter(odd)] |> sum()`. A comprehension builds its whole array before anything reads it, so its source must end. `[n * n for n in from(1)]` never finishes, and the compiler reports an `unbounded-comprehension-source` warning for it. For an unbounded sequence, or one to read lazily, use the lazy form below.

The same clauses in braces make a lazy comprehension. Its result is a `Pipe[T]` of the element's type, not an array:

```ghul
let primes = {n for n in from(2) if is_prime(n)}

primes |> take(10)                                   // the first ten primes
```

A lazy comprehension produces its elements one at a time, as the pipe is read. So its source can be infinite, and elements that are never read are never computed. A lazy comprehension is a generator literal (see [generators](#generators)). So it captures the variables it reads as any function literal does, and each read runs its clauses again. You can use `|>` with it as with the array form. Inside an interpolated string, `{{` is an escaped brace. So an interpolation that starts with a lazy comprehension needs a space: `"{ {x * 2 for x in xs} }"`.

The loops of a comprehension belong to the comprehension. A `break` or `continue` inside a comprehension cannot leave it. A comprehension cannot contain a `yield`, an `await` or a `try`. A function literal inside a comprehension is a separate body, and these restrictions do not apply to it.

## displaying values

The runtime converts any value to text in two ways:

- `$(value)` gives the text a program shows to its user. String interpolation uses `$` for a value whose type doesn't have text of its own (see [types and literals](#types-and-literals)).
- `inspect(value)` gives the detailed form for a REPL or a debugging session. It has the same structure as `$`, and quotes strings and characters wherever they appear inside a value.

Both accept any value. An absent value is written `null`. `$` doesn't need a `use`. `inspect` is in `Ghul`.

```ghul
use Ghul.inspect

struct POINT(x: int public, y: int public)

$(["one", "two"])                 // [one, two]
inspect(["one", "two"])           // ["one", "two"]
inspect("top")                    // top
$(POINT(3, 4))                    // POINT(x = 3, y = 4)
inspect((1, "one", 'c', true))    // (1, "one", 'c', true)
```

Only `inspect` quotes a string or character, and only inside another value. A string or character passed directly to `inspect` is the whole result, and is written unquoted. `$` and `inspect` write a value by the first of these rules that applies:

1. An absent value is `null`. A `bool` is `true` or `false`.
2. A type that implements `Ghul.Displayable` writes itself (see [language details](docs/details.md#displaying-values)).
3. A tuple is written as its elements in parentheses. A map entry is written as `(key, value)`.
4. A type that declares its own `to_string` is written with that `to_string`, even when it is also a sequence. The runtime's own pipes, and generators, are the exception: their `to_string` writes their elements, and they are written as sequences.
5. A sequence, such as an array, a list or a pipe, is written as its elements in brackets.
6. A class, struct or union variant compiled by ghūl, without a `to_string` of its own, is written as its type and members: `POINT(x = 3, y = 4)`, `Shape.DOT(size = 2)`.
7. A value of a type from another language, without a `to_string` of its own, is written as its .NET type name. Its members are not read, because a property getter can do anything. For example, reading a task's result waits for the task.

A sequence is written up to 100 elements, followed by `, ...]`. So an unbounded pipe can be written. Stopping at 100 elements doesn't affect the next read of the value. A value that contains itself is written `<cycle>` where it recurs. The same value in two places is written in full both times.

*More detail on this section: [language details](docs/details.md#displaying-values).*

## generics

See <https://ghul.dev/generics.html>.

Classes, structs, traits, unions, methods and global functions can take type parameters. Write the type parameters in brackets after the name:

```ghul
print_something[T](value: T) => write_line("something is {value}");

struct BOX[T] is
    item: T;
    init(item: T) is self.item = item; si
si
```

Code can do little with a value whose type is an unbounded type parameter. It can store, pass and return the value, compare it with `=~`, and call the methods of `object` on it. A **bound** on the type parameter, `[T: Bound]`, makes the value behave as the bound type, so code can use the bound's members:

```ghul
trait Named is name: string; si

greet[T: Named](x: T) => write_line("hello {x.name}");
```

A type parameter can have several bounds, joined with `/\`: `[T: Named /\ Sized]`. The value then behaves as each bound, so code can use a member of any bound. The type argument must satisfy every bound. A comma declares a separate type parameter; it does not add a second bound.

A bound can also be a **kind**:

- `class`: a reference type
- `struct`: a value type
- `optional`: a type that can be absent
- `init`: a type with an accessible parameterless constructor. An abstract class, an array and a function type don't satisfy it

You can combine kinds with each other and with a type bound. Separate them with spaces, and don't put them in parentheses:

```ghul
find[T: class init](key: string) -> T;
build[T: Named class init](name: string) -> T;
build[T: Named /\ Sized class init](name: string) -> T;   // two bounds plus kinds
```

If a type parameter has the `init` or `struct` constraint, you can construct it without arguments, as `T()`, or as `_()` if the context expects a `T`:

```ghul
make[T: init]() -> T => T();

let xs = make[LIST[int]]();                  // calls LIST[int]'s own init()
let n = make[int]();                         // 0
```

`T()` calls the parameterless `init` that the type argument declares. If the type argument is a value type that doesn't declare one, `T()` returns its default value. You can't pass arguments to it: `T(1)` is an error.

The compiler also enforces the CLR kind constraints of an imported generic (`where T : class`, `struct`, `new()`), when it resolves a type argument.

You can write type arguments explicitly (`print_something[int](1234)`). Usually the compiler infers them, from these sources:

- the call arguments of a function or method
- the constructor arguments of a generic class, struct or variant
- the context, when the arguments do not decide every type argument: the return type, the type of a `let`, the left side of an assignment, or the parameter that the call is passed to
- how an untyped immutable local initialized with the call is used later in the body
- the other variants of the same union it is joined with, in the arms of an `if` or `case` or the values assigned to one local: `if c then RESULT.OK(1) else RESULT.ERROR("no") fi` is a `RESULT[int, string]`
- for a generic function used as a value, the function type of the slot it is assigned to

```ghul
print_something(1234);                       // T inferred as int
let b = BOX("hello");                        // BOX[string]
let r: RESULT[int, string] = RESULT.OK(42);  // OK's arg pins T = int;
                                             // the LHS pins S = string
takes_int(zero_of(1));                       // zero_of[T](n: int) -> T:
                                             // the slot pins T = int
```

When neither the arguments nor any later use decides a type argument, the construction or call is an error: `cannot infer type here`, or `cannot infer the type of` the local that it initializes. Write the type argument explicitly: `BOX[int]()`.

*More detail on this section: [generics](docs/generics.md#generics).*

## type inference

See <https://ghul.dev/type-inference.html>.

The compiler infers types widely, but inference is **function-local**, with one wider scope. You always write out the signature of a method, and the signature of a namespace-scope function in a file with a namespace block. The compiler infers types only inside bodies. In a file without a namespace declaration, or in a file with a whole-file namespace, if you leave types out of a function's signature, the compiler infers them from the whole file (see [namespaces and `use`](#namespaces-and-use)). Inside a body, the compiler infers the types of local variables, loop variables, destructured variables, the parameters and return types of function literals and nested named functions, and the type arguments of generic calls.

Inference also uses later code. If a variable's declaration doesn't give type information, the variable takes its type from how the same body uses it later. This includes the operations the body performs on the variable and, for a function, its own recursive calls. The compiler narrows local variables, fields and store-free properties (see [narrowing](docs/narrowing.md#type-narrowing) for how long each kind of fact lasts). The inferred type of a `let` variable is never visible outside the function that declares it.

## .NET interop

See <https://ghul.dev/dotnet-integration.html>.

The compiler compiles ghūl to .NET IL, and ghūl code can use most types in any .NET assembly. The compiler converts .NET names to ghūl conventions:

- Method, property and field names become `snake_case`.
- Enum members become `UPPER_SNAKE_CASE`.
- Type names keep their .NET names, without .NET's generic arity suffix, except a short list of core types that ghūl renames, listed below: in `UPPER_SNAKE_CASE` if an abstract alternative exists (`LIST`, `MAP`, `SET`, ...), and in `PascalCase` if one doesn't (`StringBuilder`, `DateTime`, `Future`, ...). So `SortedSet<T>` is `Collections.SortedSet[T]`.
- The namespace `System.Collections.Generic` is `Collections`, and `System.IO` is `IO`.

Some common types have different names:

- `System.Console` is `IO.Std`.
- `IReadOnlyList<T>` is `Collections.List[T]`, written `T[]`. A .NET array `T[]` is `ARRAY[T]`.
- `IReadOnlySet<T>` is `Collections.Set[T]`.
- `IEnumerable<T>` is `Collections.Iterable[T]`.
- `IComparable<T>` and `IEquatable<T>` are `Ghul.Comparable[T]` and `Ghul.Equatable[T]`.
- `Task` and `Task<T>` are `Concurrency.Future` and `Concurrency.Future[T]`, and `TaskCompletionSource` and `TaskCompletionSource<T>` are `Concurrency.Completer` and `Concurrency.Completer[T]`.
- `IComparer<T>` and `IEqualityComparer<T>` are `Collections.Comparer[T]` and `Collections.EqualityComparer[T]`. So the .NET classes `Comparer<T>` and `EqualityComparer<T>` are `Collections.ComparerBase[T]` and `Collections.EqualityComparerBase[T]`.

The dotnet-integration page has the full table of names.

The core types have ghūl names in ghūl namespaces:

- `System.Exception` is `Ghul.Exception`. The common exceptions in `System` are also in `Ghul`: `Ghul.InvalidOperationException`, `Ghul.NotImplementedException`, `Ghul.ArgumentException` and the others.
- `System.Text.StringBuilder` is `Text.StringBuilder`.
- `System.Globalization.UnicodeCategory` is `Text.UnicodeCategory`.
- The regular expression types in `System.Text.RegularExpressions` are `Text.Regex`, `Text.Match`, `Text.Group`, `Text.MatchCollection`, `Text.GroupCollection` and `Text.RegexOptions`.
- The date and time types are in `Time`: `System.DateTime`, `System.DateTimeOffset` and `System.TimeSpan` are `Time.DateTime`, `Time.DateTimeOffset` and `Time.TimeSpan`, `System.DayOfWeek` and `System.DateTimeKind` are `Time.DayOfWeek` and `Time.DateTimeKind`, `System.Diagnostics.Stopwatch` is `Time.Stopwatch`, and `System.Globalization.ISOWeek` is `Time.IsoWeek`.
- The rest of the text family is in `Text`, beside `Text.StringBuilder` and `Text.Regex`: `System.Text.Encoding` is `Text.Encoding`, `System.Text.Rune` is `Text.Rune`, `System.Globalization.CultureInfo` is `Text.Locale`, `System.Globalization.NumberStyles` is `Text.NumberStyles`, `System.Text.UTF8Encoding`, `ASCIIEncoding`, `UTF32Encoding` and `UnicodeEncoding` are `Text.UTF8_ENCODING`, `Text.ASCII_ENCODING`, `Text.UTF32_ENCODING` and `Text.UTF16_ENCODING`, `System.Globalization.StringInfo` and `TextInfo` are `Text.StringInfo` and `Text.TextInfo`, and `Ghul.StringComparison` and `Ghul.StringSplitOptions` are `Text.StringComparison` and `Text.StringSplitOptions`. On the wasm and native targets the only locale is the invariant one: the invariant and current locales are the same, and formatting, parsing and changing case work the same whichever locale is passed. The members of `Text.Locale` whose .NET names contain `Culture` drop the word: `invariant`, `current` and `current_ui` are `InvariantCulture`, `CurrentCulture` and `CurrentUICulture`; `installed_ui`, `default_thread_current`, `default_thread_current_ui`, `create_specific`, `get`, `get_by_ietf_language_tag`, `get_locales`, `get_console_fallback_ui`, `is_neutral` and `locale_types` follow the same rule. On the wasm and native targets, the core library declares `invariant`, `current` and `current_ui`. The compiler renames the other .NET names with culture in them in the same way: `System.Globalization.CultureTypes` is `Text.LocaleTypes` (members such as `NEUTRAL_LOCALES`), `CultureNotFoundException` is `Text.LocaleNotFoundException`, `System.Reflection.AssemblyCultureAttribute` is `Ghul.Reflection.AssemblyLocaleAttribute`, `StringComparison` has `CURRENT_LOCALE`, `CURRENT_LOCALE_IGNORE_CASE`, `INVARIANT_LOCALE` and `INVARIANT_LOCALE_IGNORE_CASE`, `RegexOptions` has `LOCALE_INVARIANT`, and `StringComparer` has `current`, `current_ignore_case`, `invariant` and `invariant_ignore_case`. The old spellings of the members (`invariant_culture`, `current_culture`, `get_culture_info` and the rest) still compile on .NET, and `invariant_culture` and `current_culture` also still compile on the wasm and native targets. The renamed enum members (`CURRENT_CULTURE` and the others) and the `RegexOptions` member don't have a second name: the old ones are gone. `System.Text.Encoding.Unicode` is `Text.Encoding.utf16` on every target; `unicode` is not a name for it.
- `Text` has functions for numbers in a base and bytes as text: `to_base(value, base)` writes an integer in base 2, 8, 10 or 16, and `from_base(text, base)` reads one back as a `long?`; `to_hex`, `to_hex_lower` and `from_hex` write and read bytes as hexadecimal; `to_base64` and `from_base64` do the same in Base64. Each `from_` function returns null for text it can't read. `System.Convert` is still there and still throws.
- The bit-level numeric types are in `Ghul.Math`, beside the maths functions: `System.Numerics.BitOperations` is `Ghul.Math.BitOperations` and `System.BitConverter` is `Ghul.Math.BitConverter`. `System.Numerics.Complex` is the built-in `complex`.
- The reflection types are in `Ghul.Reflection`, beside `Ghul.Type`: `System.Reflection.Assembly`, `FieldInfo`, `ParameterInfo`, `ConstructorInfo`, `MethodInfo`, `PropertyInfo`, `BindingFlags` and `AmbiguousMatchException` are the same names in `Ghul.Reflection`, and `System.Activator` is `Ghul.Reflection.Activator`. On every target, `Ghul.Reflection.get_type(name)` finds a type by the name the source gives it. `get_function(name)` and `get_function(name, types)` find a global function by the name the source gives it, such as `Ghul.Math.abs`, and return it as a static `MethodInfo`.
- The language's own types are in `Ghul`: `System.GC`, `System.ObsoleteAttribute`, `System.Runtime.CompilerServices.MethodImplAttribute` and `MethodImplOptions` are `Ghul.GC`, `Ghul.ObsoleteAttribute`, `Ghul.MethodImplAttribute` and `Ghul.MethodImplOptions`, and `System.IFormattable` is `Ghul.Formattable`. The types the core library also provides on the wasm and native targets have their ghūl names on .NET too: `System.Index` and `System.Range` are `Ghul.Index` and `Ghul.IndexRange`, and `System.Enum` and `System.Attribute` are `Ghul.Enum` and `Ghul.Attribute`.
- The asynchronous-function protocol is in `Concurrency`: `System.Runtime.CompilerServices.IAsyncStateMachine`, `INotifyCompletion` and `ICriticalNotifyCompletion` are `Concurrency.AsyncStateMachine`, `Concurrency.NotifyCompletion` and `Concurrency.CriticalNotifyCompletion`, and `AsyncMethodBuilderAttribute` is `Concurrency.AsyncMethodBuilderAttribute`.
- `System.Threading.Thread`, and the types in `System.Threading.Tasks` other than `Concurrency.Future` and `Concurrency.Completer`, such as `System.Threading.Tasks.ValueTask`, keep their .NET names.
- `System.Uri` is `IO.Uri`.
- The hashes are in `Crypto`: `System.Security.Cryptography.MD5`, `SHA1` and `SHA256` are `Crypto.MD5`, `Crypto.SHA1` and `Crypto.SHA256`, and each has `hash_data(bytes)`, which returns the digest. `System.Security.Cryptography.RandomNumberGenerator`, the secure generator, is `Crypto.RandomNumberGenerator`.
- `System.Random` is `Ghul.Random`.
- `System.Type` is `Ghul.Type`.
- `System.Lazy<T>` is `Ghul.Lazy[T]`.
- `System.FlagsAttribute` is `Ghul.FlagsAttribute`.
- `KeyValuePair<K, V>` is `Collections.KeyValuePair[K, V]`. `Ghul.Box`, `Collections.PriorityQueue`, `Ghul.Pipes.IndexedValue` and `Ghul.Interop.Pinned` are the PascalCase names of the library types.
- `IComparer<T>` and `IEqualityComparer<T>` are `Collections.Comparer[T]` and `Collections.EqualityComparer[T]`, as above.

These are the only names for these types, on every target: the compiler doesn't find the .NET name of a type in this list, or any earlier ghūl spelling of it, such as `Text.STRING_BUILDER`.

`Ghul.Equatable[T]` and `Ghul.Comparable[T]` are declared with operators, not named methods. `Ghul.Equatable[T]` requires `=~`, and `Ghul.Comparable[T]` requires `<>`. So a type implements them by defining the operator. Every .NET type that implements these interfaces gets the operator too. This is how `=~` compares a `System.DateTime`, and how the relational operators order a `System.Version`.

```ghul
class BOX: Ghul.Comparable[BOX], Ghul.Equatable[BOX] is
    _v: int;

    init(v: int) is _v = v; si

    <>(other: BOX) -> int => _v - other._v;
    =~(other: BOX) -> bool => _v == other._v;
si
```

The parameter is declared non-optional. The compiler handles presence where the operator is used, so the body receives only present values. On a reference type, an optional parameter is also valid. Use it for a body that checks for a null from a caller in another language, without the compiler reporting the check as redundant. A value type does not have this option, because its `T?` is a different type.

`<>` gives the order of its operands: negative when the left operand is less, zero when neither is less, and positive otherwise. The relational operators use `<>`: `a < b` is `a <> b` compared with zero. So defining `<>` gives a type all four relational operators.

Defining `=~` also decides how .NET compares the type, when `get_hash_code` is also defined. For a type that declares both, the compiler synthesises a matching `Equals(object)`. So the operator runs when the runtime compares values: when the value is a dictionary key, or when a collection searches for it. Without `Equals(object)`, .NET compares a class by reference and a struct field by field, and does not use the operator. An explicit `equals(other: object?)` member replaces the synthesised one.

A type needs both `=~` and `get_hash_code`, because .NET requires equal values to have equal hashes, and a hash-based collection checks the hash first. A type that defines neither is consistent, because it compares and hashes by identity. So a type that defines only `=~` gets an `equality-without-hash` warning, and the compiler does not synthesise `Equals(object)` for it. The compiler does not synthesise the hash, because an operator can ignore some of the fields it reads, and a hash of all the members would then disagree with the operator.

Every `=~`, `<>` and `~`, a member or one declared at namespace scope, must be `pure`: declared `pure`, or provably store-free. Otherwise it is a compile error. The compiler assumes that both operators are pure on an operand whose type is known only later, such as a function literal parameter. It also assumes that `=~` is pure when a comparison goes through `EqualityComparerBase[T].default` (see [.NET interop in depth](docs/dotnet.md#net-interop)). At these call sites the compiler can't check what the implementation does, so an implementation that could store would make this assumption unsound. Most bodies are provably store-free without an annotation: comparisons of fields and properties, and calls to another type's `=~` or `<>`. Add `pure` when the body does more than the analysis can follow, such as a loop or a call that the analysis cannot bound. An override of a pure `=~` or `<>` must also be pure, as for any other [pure function](#type-narrowing).

A keyword is a reserved word, so using one as a name is an error. To use a keyword as a name, put a backtick before it: `` `class `` is the identifier `class`.

A static property or field is `snake_case`, even when it looks like a constant, because only enum members become `UPPER_SNAKE_CASE`. So `CancellationToken.None` is `System.Threading.CancellationToken.none`.

An **indexer** is the one member that code reaches only through its own syntax. .NET does not fix an indexer's name: the property has the name its declaring language chose, and an attribute on the type gives that name. `System.String` and `Text.StringBuilder` both call theirs `Chars`. You never write the name: for `[` and `]`, the compiler finds the indexer whatever its name is.

```ghul
let initial = name[0];
```

The accessors of an indexer are not members of their own, so naming one directly is an error. You use a .NET indexer that takes several arguments the same way, as `board[1, 2]`. You can't use a .NET member whose signature has a multidimensional array (`int[,]`) from ghūl, and using one is an error.

You don't reach a **nested** .NET type through its enclosing type. The nested type is in the enclosing type's namespace, with a name that joins the type names with `_`. So you write `System.Environment.SpecialFolder` as:

```ghul
let home = System.Environment.get_folder_path(System.Environment_SpecialFolder.USER_PROFILE);
```

You can pass a function literal directly where a .NET **delegate** type is expected. The compiler compiles the literal as that delegate:

```ghul
let xs = Collections.LIST[int]();

xs.sort((a: int, b: int) -> int => b - a);          // System.Comparison[int]

let is_even: System.Predicate[int] = n => n % 2 == 0;
```

The literal's parameter types come from the expected delegate, so they don't need an annotation. `Func` and `Action` are different: the compiler represents ghūl's own function types with them. So a `(int) -> bool` value is a `System.Func<int, bool>` in IL, and passes to a `Func` parameter without conversion in either direction. Write the ghūl form, `(int) -> bool`, and do not name `Func` directly.

Every other delegate type is a distinct .NET type, not another way to write `(int) -> bool`. So the compiler doesn't accept a function **value** stored in a variable where such a delegate is expected:

```ghul
let compare = (a: int, b: int) -> int => b - a;     // a function value
xs.sort(compare);                                   // error: not assignable to System.Comparison[int]
```

Declare the variable with the delegate type instead. The variable then holds that delegate from the start:

```ghul
let compare: System.Comparison[int] = (a: int, b: int) -> int => b - a;
xs.sort(compare);
```

Or construct the delegate explicitly from the function value, by calling the delegate type like a constructor:

```ghul
let compare = (a: int, b: int) -> int => b - a;     // a function value
xs.sort(System.Comparison[int](compare));
```

A global function, or a static or instance method, used **by name** is different from a stored function value. The name converts directly wherever a function type *or* a named delegate type is expected, because the compiler uses the method itself, and does not need an existing value to wrap.

```ghul
compare_descending(a: int, b: int) -> int => b - a;

apply(f: (int, int) -> int) -> int => f(3, 5);

apply(compare_descending);                          // ok - no lambda wrapper needed

xs.sort(compare_descending);                        // ok - System.Comparison[int]

let f = compare_descending;                         // f: (int, int) -> int
```

If you use a type by name where a function type or a named delegate type is expected, the name stands for the type's **constructor** as a function value. The expected type's parameter types choose the constructor, as a call's arguments would, and a generic type takes its type arguments from them, or from the expected return type. A constructor doesn't have a method that a delegate can point at, so the compiler synthesises a function that constructs the type, once for each type it is used at in a function body. The scalar types' converting constructors are values in the same way.

```ghul
class PERSON(name: string public, age: int public) is si

let people = pairs |> map(PERSON);                  // (string, int) -> PERSON
let widened = xs |> map(double);                    // (int) -> double
let boxed = words |> map(BOX);                      // BOX[string], from the element type
let make: (string) -> PERSON = PERSON;              // the one-parameter constructor
```

The compiler resolves an overloaded name against the function or delegate type that the reference must match, in the same way that a call's argument types choose an overload. When there isn't such a type, an ambiguous name is an error; the compiler does not guess.

A pragma whose name is not a compiler built-in names a .NET **attribute**. The compiler emits the attribute on the declaration that the pragma is written on. That declaration can be a class, trait, struct, union, variant or enum; a function or method; a field or property; or one parameter in the parameter list of a function, method or function literal. The short form `Foo` resolves to `FooAttribute` when there isn't a plain `Foo`. This applies in a `use` as well as in a pragma. So `use System.Obsolete` imports `System.ObsoleteAttribute`, and `use Marker = System.Obsolete` imports it as `Marker`. Attribute arguments can be positional, named (`name = value`), arrays, or `typeof`. An integer or enum argument can combine constants with `|`, `&` and `^`, as in `AttributeTargets.CLASS | AttributeTargets.METHOD`:

```ghul
@Ghul.Obsolete("use PRODUCT instead")
class LEGACY_PRODUCT is
    init() is si
si

get_product(
    @Microsoft.AspNetCore.Mvc.FromServices() store: ProductStore,
    @Microsoft.AspNetCore.Mvc.FromRoute() index: int
) -> Concurrency.Future[IResult] is
    ...
si

app.map_get(
    "/products/{index}",
    (@Microsoft.AspNetCore.Mvc.FromRoute() index: int, store: ProductStore) -> Concurrency.Future[IResult] is
        ...
    si
);
```

*More detail on this section: [.NET interop in depth](docs/dotnet.md#net-interop).*

## compilation targets

See <https://ghul.dev/webassembly.html>.

`--target` chooses the target. `dotnet` is the default, and writes a .NET assembly. `wasm` writes a WebAssembly module that uses the GC proposal, and a JavaScript loader next to it. The module file has the extension `.wasm` (the compiler adds it to a name without an extension), and the loader has the same name with the extension `.mjs` and finds the module beside it. The loader ships with the core library, as `ghul-core/host/loader.mjs`, and `--wasm-loader <path>` names the copy to write; the compiler refuses to build a wasm executable without it. `ghul build` passes it for you. The loader runs the module under Node.js 22.19 or later on the 22 line, 24.15 or later on the 24 line, or 25 or later. Node 23 cannot run it. `native` writes a native executable (see [compilation targets](docs/targets.md#compilation-targets)). `llvm` is another name for the same target. The same source builds for each target, and has the same meaning on each. If the `wasm` target cannot compile something yet, it reports an error; it never compiles the code with a different meaning.

The wasm and native targets both behave like a .NET program configured for invariant globalization (`System.Globalization.Invariant`). Strings compare and sort by code unit, and numbers and dates have the same format on every machine. To get the same behaviour in a .NET program, set `<InvariantGlobalization>true</InvariantGlobalization>` in its project.

*More detail on this section: [compilation targets](docs/targets.md#compilation-targets), [conditional compilation](docs/targets.md#conditional-compilation), [foreign functions](docs/targets.md#foreign-functions), [functions C calls](docs/targets.md#functions-c-calls), [what differs on the wasm target](docs/targets.md#what-differs-on-the-wasm-target).*
