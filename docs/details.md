# ghūl: language details

Read this file when you need a specific rule. It continues sections of [GHUL.md](../GHUL.md), the language reference, under the same headings. GHUL.md is loaded with every session. This file is not.

## naming conventions

GHUL.md says that a name starting with an underscore is private to the assembly that declares it. Inside that assembly, the rule depends on the kind of declaration. A **member** (a method, field or property) is restricted further, by default to its own declaring class. A **type**, **global function** or **global variable** doesn't have a declaring class, so for these the underscore means only "private to this assembly".

A compiler flag sets how far the member restriction reaches:

- `--underscore-access private` (the default): an underscore member is visible only to its declaring class.
- `--underscore-access protected`: an underscore member is visible to its declaring class and its subclasses in the same assembly.
- `--underscore-access legacy`: the old behaviour. The compiler doesn't enforce anything, and emits underscore methods and types as public, so they are visible outside the assembly.

A reference from elsewhere *inside* the assembly that breaks the policy is an error. The compiler still allows the access, so the error does not cause further errors.

You can write an identifier in any script:

- A letter of any script can start an identifier.
- A letter, a digit, a combining mark or a connecting punctuation mark can continue an identifier.

This is the set that C# allows, without the format characters. A zero-width joiner and a bidirectional control are format characters. They render as nothing, so a name that contains one looks like a different name. A format character inside an identifier is an error, and the error names the character. Only the basic multilingual plane is covered. A character above it is written as a surrogate pair, and the scanner reads a surrogate pair as two characters. A symbol is an operator character, and a letter is an identifier character, so a character can't be both. So an operator spelled `×` and an identifier spelled `naïve` are each what they look like.

The naming conventions use Unicode case. A character that has an upper-case and a lower-case form is checked in any script. So `ТИП` is a concrete class name, and `μέγεθος` is a property name. A character that doesn't have either form doesn't count as upper or lower case. So a name written entirely in a script without case, such as Chinese, Japanese, Arabic or Hebrew, is valid for any kind of declaration, and the compiler doesn't give a warning for it.

## namespaces and `use`

The compiler puts the definitions of a source file without namespace declarations in the root namespace, so a global defined in one file is visible in every other file, including a file that declares a namespace, and in any assembly that references the project. A type defined there doesn't have a namespace on any target. Two such files that define the same name redefine it, which is an error. The compiler still accepts `--global-namespace`, but the flag doesn't have any effect. When a file declares any namespace, every definition in the file must be inside a namespace.

A whole-file namespace (`namespace N` without an `is` ... `si` body) is one instance of its namespace, as a namespace block is: instances of the same name across files combine. It must be the first declaration in the file, after any `@@` pragmas, and cannot be nested inside another namespace. A file with a whole-file namespace can carry top-level statements; a file with a namespace block cannot.

The compiler collects a file's top-level statements into a synthesised entry-point function.

- The entry point has the two signatures that the runtime can give an entry point (see [functions](../GHUL.md#functions)). The statements can read the command-line arguments as `args` and the process environment as `env`. A private `_entry(args: ARRAY[string])` wrapper passes them in.
- `args` and `env` are the entry point's own parameters. So a `let` that declares a global variable named `args` or `env` is an error. Use another name. A `let` of either name inside a nested block among the statements is an ordinary local, and hides the parameter as anywhere else.

A `let` among the top-level statements declares a global variable:

- The top-level statements after the `let` can read it, and so can the functions and types that the file defines below it.
- Its type is inferred exactly as a local variable's type is.
- A bare `let` cannot be assigned anywhere. A `let ... mut` can be reassigned by later top-level statements and by functions, so it is shared state.
- A `let` among the top-level statements is a statement, so it is in scope from where it is written and not before. Reading or assigning it above its `let` is an error. This applies to another top-level statement, to a function literal written in one, to the `let`'s own initializer, and to the body of a function or type that the file defines above it. The statements run in order, so above the `let` the value does not exist yet. Code written below the `let` is meant to be able to use it.
- This rule is about where the name is written. It does not guarantee when the code runs: a function written below the `let` can still be called from above it. The rule is the same for every reader, and it states what the `let` is for.
- For state that code anywhere in the file should be able to use, in any order, use a namespace-scope declaration (`count: int;`). A declaration is a definition, not a statement, so it doesn't have a position that code could read it above.
- A `let` inside a nested block among the top-level statements is an ordinary local of that block.
- A top-level `let` is a global, like the file's other definitions. So a top-level `let` and a global function, global variable or type with the same name, in any file, is a redefinition error. Only its own file can read or assign it.

A program has at most one file of top-level statements, and those statements are its entry point. Top-level statements in more than one file are an error, and so are top-level statements beside a function that the `--entry` name matches (`entry` when the flag is not given). Each error names both places. If a function with another name is marked with an `@entry` pragma, the program starts there, even if the program has top-level statements. The compiler still compiles the top-level statements, so the function can call the functions that their file declares. The top-level statements don't run, and the compiler reports a `top-level-statements-not-run` warning for them.

The run-time checks that a `--submission` build adds (see [sessions and submissions](sessions.md#namespaces-and-use)) report what went wrong. They do not make the earlier step correct. The earlier step's compiled code still assumes the hierarchy that it was compiled against. To make it correct again, run that step again against the hierarchy as it is now.

When `--entry` names a function that doesn't exist, the compiler reports a `top-level-statements-not-run` warning at the file's first top-level statement, and an executable build reports that no function matches the name.

An ordinary pragma applies to the one definition or statement after it. So it can't apply to a warning reported at a top-level statement, because the statement isn't inside any definition. `@@pragma(...)`, with a doubled `@`, is a **file-level** pragma. Write file-level pragmas before everything else in the file. They cover the whole file, not one definition:

- `@@suppress("slug")` covers every diagnostic in the file, including those at top-level statements.
- `@@precedence(...)` sets an operator's precedence for the rest of the file's parse. Unlike the per-definition `@precedence`, it is not restored at the end.
- `@@IF.<name>()` leaves the whole file out of the build when `<name>` is off, both definitions and top-level statements. In a source shared between targets, use this to keep a file to one target (`@@IF.dotnet()`, `@@IF.wasm()`, `@@IF.source_core()`).

A `@@` pragma anywhere except the very start of the file, such as after a `use`, a definition or a top-level statement, is an error:

```ghul
@@suppress("top-level-statements-not-run")

use IO.Std.write_line;

write_line("hello");
```

A file's first two bytes can be `#!`, starting a line in the style of a Linux shebang that names an interpreter. The compiler recognises this line only as the very first thing in the file, and skips it, so a file with one still compiles. The parser ignores the line completely, and the line doesn't count for the rule that a file-level `@@` pragma must be the first thing in the file. So write a `@@` pragma directly after the shebang line.

`use X.*` imports every usable member of `X` at once. `X` is a namespace, a class, a struct, a union or an enum:

- On a namespace, it is the same import as `use X;`, because a namespace's members are visible without qualification either way.
- On a class, struct or union, it imports every static field, property, method and operator. On a union it also imports every variant. It never imports instance members or constructors, because neither means anything without a receiver.
- On an enum, it imports every member.

Each name comes into scope exactly as if it were imported by its own `use`. So if a wildcard import collides with a name, the compiler reports the ordinary duplicate-use error:

```ghul
use Collections.*;               // every public symbol in the namespace - same as `use Collections;`
use MATH_CONSTANTS.*;            // every static member of a class
use Suit.*;                      // every member of an enum
use Result.*;                    // every variant (and static member) of a union
```

An alias cannot name a wildcard import. `use name = X.*;` is an error, because a wildcard stands for several imports, not one value that a name could refer to.

You can't name one namespace at all. `Ghul.Internal` holds the attributes that carry language facts from the compiled assembly to the assembly that reads it, such as whether a class is closed, or which variant of a union a type is. These attributes record what the compiler established, not something a program chooses. So if you name one from source, the compiler reports that the symbol is not found, and completion doesn't list any of them. In the assembly that declares them, the compiler treats those declarations as ordinary symbols.

A type alias is another name for the type it names, not a type of its own. So the alias and the type are interchangeable in both directions. A `(index: int, value: string)` value is an `IndexedString`, and an `IndexedString` is accepted wherever the tuple type is. This holds for every kind of aliased type, so code that accepts the aliased type doesn't need to know about the alias.

Constructing through an alias constructs the aliased type, so `Numbers()` builds a `Collections.LIST[int]`. Construct a generic alias with its type arguments written: `StringMap[int]()`. You can leave off the type arguments only when the alias passes its own type parameters directly to a class, as `use Box[T] = BOX[T]` does. Then the compiler infers them for `Box(42)` as it would for `BOX(42)`. A tuple doesn't have a constructor, so an alias of a tuple doesn't have one either.

An alias can have type parameters, which its aliased type uses like any other type parameters:

```ghul
use Pair[A, B] = (first: A, second: B);
use StringMap[V] = Collections.MAP[string, V];

swap[A, B](p: Pair[A, B]) -> Pair[B, A] => (first = p.second, second = p.first);
```

`StringMap` names `MAP` with its first type argument supplied. You can't express this in ghūl without an alias. You can define aliases in terms of each other (`use IntPair = Pair[int, int];`), in any order, because the compiler resolves an alias where it is first used, not where it is written.

An alias is transparent, so you can't define it in terms of itself, directly or through other aliases, because the type wouldn't have an end. Such a definition is an error. A type that refers to itself must be a `class` or a `union`, which are types of their own.

An alias has the same scope as any other `use`. It belongs to the namespace block that contains it, and to use the same alias in another block, you must declare it again there. Callers are not affected, because a signature written with an alias is a signature in the aliased type.

GHUL.md describes `use default`. Importing a name that the set already includes doesn't add anything, and isn't a duplicate. So `use default` together with `use Ghul.Pipes` is valid. A function of your own with the same name as a function in the set joins it in one overload group, and the compiler resolves each call against both:

- When your function fits the arguments as well as an imported generic function does, and each of its parameters is at least as specific, the compiler chooses your function.
- The compiler chooses the imported function when it fits better, or when your parameter is a catch-all type such as `object`.

To make every call use your own function, leave that name out of the imports, by replacing `use default` with the specific `use` statements that the file needs. Or give your function a different name.

`--default-use` replaces the set with a project's own set. It takes a comma-separated list, and you can give it more than once. Naming any name at all leaves the default set out completely. So to import only the collections, name only the collections. In a project built by MSBuild, name them in one property: `<GhulDefaultUses>Collections;IO.Std.write_line</GhulDefaultUses>`. A name in a project's own set that is not defined is an error. An entry can be `alias=name`, which imports the name under a different name: `dbl=double` imports `double` as `dbl`, usable both as a type and as a conversion. An explicit `use` of the alias in a file wins over the set's, as it does for a plain name.

`--implicit-default-use` gives every file that doesn't declare a namespace an implicit `use default`, after the file's pragmas and before everything else. Use this flag when you run a one-file script directly, so that the script can use `write_line`, the pipes and the collections without importing them. A file that declares a namespace doesn't get an implicit import, because each of its namespace blocks declares its own imports. An explicit `use default` in the file as well is harmless. A function that the file defines joins a function of the same name from the set, as with an explicit `use default`.

## comments

A doc comment block is the sequence of `///` lines that ends on the line directly above the declaration. When the declaration has pragmas, the block ends directly above the first pragma. If a blank line, another comment or any code comes in between, the block doesn't document anything. Classes, structs, traits, unions and their variants, enums and their members, functions, methods, properties and global variables can have a doc comment. A member added in a `partial` or `impl` block can have one, like any other member.

The text is Markdown. The compiler removes each line's `///` and one following space, and shows the rest as written. So a `///` line without anything else on it is a paragraph break. Describe arguments in a bullet list, with one `- name: description` line for each argument. A comment that starts with four or more slashes is an ordinary comment, so you can use a row of slashes as a divider.

## source file size

A source file can have up to 130,000 lines, each up to 16,000 characters long. The compiler reports the first character past either limit, `line-too-long` or `file-too-long`. It doesn't read any more of that file, and the file doesn't contribute any definitions to the build.

## statement terminators

`--warn redundant-semicolon` reports each `;` at the end of a line. Use it in a project that is removing its terminators. It is off by default. When it is on, `--warn-as-error` and the other severity flags apply to it like any other slug. `--inlay terminator` shows the inferred boundaries as editor inlay hints: a `∘︎` wherever a statement ends without a written `;`. These are exactly the places where `redundant-semicolon` would report a `;`. It is also off by default.

## variables

A `mut` variable cannot change type after it has a type.

A bare `let` and a `let ... mut` can both take their value from `_`, the default-value expression:

- `let i = _` takes its type from the local's own annotation or from later use. `_[T]` gives the type explicitly.
- A bare `_` as a call argument takes the parameter type from the callee, when the call resolves to a single overload. If the parameter has a declared .NET default value, `_` takes that value, not the type's zero value. So passing `_` by position behaves exactly like omitting the same argument by name.
- For a `T ref` parameter, `_` discards what the callee writes. The callee receives the address of a new local that holds the default of `T`. So `System.Version.try_parse("1.2", _)` tests the text without keeping the result.
- A `_` argument is never used to infer a generic type parameter. A type parameter that only the `_` argument could decide is an error (`cannot infer type of '_' here`), and so is a call that stays ambiguous between overloads.
- `_[T]` always means the zero value of `T`, in every position. It never takes a callee's declared default.

`_(...)`, with an argument list, *constructs* the type that the context expects, instead of giving its zero value. So you can build a value without writing its type a second time:

```ghul
let xs: LIST[int] = _();
let b: BOX[int] = _(42);
```

The type comes from the same places as for a bare `_`: the annotation on a `let`, the left side of an assignment, or the parameter type of a call argument. An untyped immutable `let` initialized with `_()` takes its type from how the local is used later in the body, as a local initialized with `[]` does. So `let result = _()` followed by `return result` builds the declared return type. An optional context is unwrapped first: `let b: BOX? = _(1)` constructs a `BOX`, which then widens to the optional. If the compiler can't infer the type from anything, `_(...)` is an error (`cannot infer the type to construct here`). `_[T](...)` is not valid, because `T(...)` already does the same with the type written.

`use E` evaluates `E`, and disposes the value when the innermost enclosing block ends, on every path out of the block, including an exception. A `use` in the header of a control construct is disposed with the construct instead. A `use` in a `for` source is disposed when the loop ends. A `use` in an `if` or `elif` condition is disposed after the whole `if`. A `use` in a `case` subject or a `when` guard is disposed after the whole `case`. Each one is disposed on every path out, including an exception. A loop used as a value, such as `let v = for x in use E do break x od`, has its source disposed when the statement holding it ends. The value of `use E` is the value of `E`, so you can write `use E` wherever you can write `E`: as an initializer, an argument or an operand. The value's type must be `Ghul.Disposable`. An absent value is not disposed. Values are disposed in the reverse of the order in which their `use` ran:

```ghul
let file = use IO.File.open_read(path)
let reader = use IO.StreamReader(file)

return reader.read_line()
```

`use` disposes the value it evaluated. So reassigning a `mut` local initialized from a `use` does not change what is disposed. Inside a body, a statement can start with `use`: `use R()` alone holds a value for the rest of the block. At file or namespace level, a `use` is an import, so write a top-level statement that starts with the operator in parentheses: `(use E)`. Disposal belongs to the block or the construct, not to the expression. So `f(use R())` disposes `R()` when the block ends, not when the call returns, and `for x in use f().iterator do ... od` disposes the iterator when the loop ends. `return use E` returns a value that is already disposed.

`let use x = E` is the old spelling of `let x = use E`. You can't combine it with `mut`.

`let use ... in` is the expression form. The local is disposed when the statement that contains the expression has run. In an expression-bodied function, the local is disposed when the body has been evaluated. So you can use the form where you can't use a block:

```ghul
first_line(path: string) -> string? =>
    (let use lines = IO.File.read_lines(path).iterator in cursor(lines) |> first())
```

In the expression body of an asynchronous function that awaits, there isn't a point at which to dispose the local, so the form is an error there.

## types and literals

For `cast(v)` without a target type (see [GHUL.md](../GHUL.md#types-and-literals)), the target type comes from the declaration that the expression resolves against, not from any other operand. So a `cast(v)` in an argument or operand position takes the type of the parameter it fills. Resolution must therefore reach exactly one candidate. `cast(v)` is an error if the position doesn't supply a type at all, or if more than one overload or operator would accept it. So `cast(a) + cast(b)` is an error, and the compiler does not guess. So is a call whose overloads differ only in the parameter that the `cast(v)` fills. Hover over the `cast` keyword shows the type that the cast resolved to.

A cast that is called supplies its own target type. The arguments give the parameter types, and the context gives the return type. So the target is the function type that the call describes.

```ghul
let handler: object = read_handler();

let result: int = cast(handler)(4);    // handler converts to int -> int
```

A target in parentheses has two possible meanings, and which one applies depends on what the name in it refers to:

- `cast (T)(v)` converts `v` to `T` when `T` names a type.
- When `T` does not name a type, `cast (T)(v)` casts the value `T` and calls the result.

A target that can only be a type, such as a tuple type or a function type, always has the first meaning, because a value of such a type cannot be called.

```ghul
let widened = cast (double)(count);    // a type: count converts to double
let called = cast (handler)(count);    // a value: handler is cast, then called
```

A pipe declares its own `to_string`, which writes its elements in brackets, the same text that `$` gives it. Interpolation always uses a type's own `to_string` first. So to change how a value is interpolated, give its type a `to_string`.

A sequence of octal digits after a `\` is the old way to write a character code (`"\33"` for an escape character). It still works, and has the same meaning, but it is deprecated. It takes as many digits as follow it, so it also takes any digits after it that were meant as text. The compiler reports a `deprecated-octal-escape` warning for it. Write `\u` instead.

Any other letter, or an `8` or `9`, after a `\` is that character. It is usually meant as an escape from another language, so the compiler reports an `unrecognized-escape` warning for it. The warning gives the `\u` escape to write in place of `\a`, `\b`, `\e`, `\f` or `\v`. To keep the backslash, for example in a regular expression, double it: `"\\d"`. The compiler doesn't warn about punctuation after a `\`.

## functions

A bare name in call position (`foo(args)`) normally resolves to the nearest enclosing declaration of that name, as any other reference does. When that declaration cannot be called (a local variable, field or property that doesn't hold a function), and an enclosing scope has a function or a function-typed value with the same name, the call goes to that function instead. The compiler reports a `shadowed-non-callable` warning at the call site:

```ghul
tally(xs: int[]) -> int => xs.count;

use_tally(xs: int[]) is
    let tally = tally(xs);   // warns, then calls the function above
    write_line("{tally}");
si
```

A bare name with type arguments (`foo[int]`, whether or not it is called) follows the same rule, because a name with type arguments can only mean a type or a function.

This fallback applies only when the nearest declaration cannot be called at all. If a function's overloads do not accept the arguments, the compiler still reports the ordinary argument-mismatch error and does not look further. A name that refers to itself from inside a function literal in its own initializer is still reported as a reference to a value that does not exist yet. This differs from the direct case above:

```ghul
let f = (x: int) -> int => f(x);   // error: variable is not defined here
```

A partial application, a call with `*` for some of its arguments, evaluates everything that is not a `*` exactly once, where it is written: the receiver of a method call, the callee of a call through a function-typed value, and each written argument. The function value then holds those values, and each call of it supplies only the `*` positions. So `items |> each(counter.bump(*))` reads `counter` once, and `xs |> map(scale(*, cost()))` calls `cost` once rather than once per element. A written argument is converted to its formal's type where it is evaluated, so a value that does not fit is reported there, as in any call.

Each `*` is typed by the formal it stands in, and the overload is chosen from the written arguments, with each `*` matching any parameter type. If that leaves a `*` without a single type, the call is an error at the `*`. This happens with a lone `*` passed to an overloaded function, or a `*` in the position of a type parameter that no other argument fixes. A `*` standing for an argument-pack formal (`v: T..`) is one parameter of whatever type that formal has at the call.

A partial application of a call that doesn't store, one whose callee is declared `pure`, is a value of a pure function type. The compiler judges whether the call stores from the callee's declaration, not from what it later proves about the callee's body.

## classes

An `@equality()` pragma before a class asks the compiler to synthesise the class's `=~` and a matching `get_hash_code`. They compare the members that hold the class's state: each auto-property and each `field`, in order, with that member type's own equality. A property with a body computes its value from the state, so it does not take part. A static member belongs to the type, so it does not take part either. Non-public members take part like any other members. The pragma is the author's request for the comparison, so a member's visibility doesn't show whether the member distinguishes two values.

Two values are equal only when they have the same runtime type. So a base class value and a subclass value are never equal, in either order, and the relation is symmetric.

```ghul
@equality()
class Shape abstract is
    area() -> int;
si

@equality()
class CIRCLE: Shape is
    radius: int;

    init(radius: int) is
        self.radius = radius;
    si

    area() -> int => radius * radius * 3;
si
```

The pragma applies only to the class that it is written on. So each class in a hierarchy requests its own. An abstract class that doesn't have state of its own can request it too. This makes a comparison written against the base type resolve: `a =~ b` on two `Shape` variables dispatches to the subclass that the values actually are, and each subclass compares what it adds to its base class.

A synthesised operator serves only the class that it was synthesised for. It accepts operands of exactly that runtime type, and reads only that class's members. So a subclass of a class that has a synthesised operator must supply its own, either by requesting one with `@equality()` or by declaring `=~` and `get_hash_code`. A subclass that does neither is an error. This applies however little the subclass adds. The rule is the same for every subclass, so that every class in a hierarchy states its own equality, and the obligation never depends on whether the subclass declares a field. A subclass whose base class declares equality by hand is not affected, because the author of the base class is responsible for what they wrote.

The synthesised pair also decides how .NET compares the value, through the `Equals` bridge. So when you use a class that requests equality as a dictionary key, a lookup finds an equal value, not only the same object. If a class must compare by identity when you use it as a key in a `MAP` or a `SET`, don't request equality for it.

Requesting equality on a class that already declares `=~`, `<>`, `get_hash_code`, or an `equals` that takes an `object`, is an error, because the request contradicts what is declared. Requesting it on an `open` class is also an error. Enforcing the subclass rule above needs every subclass to be visible, and another assembly can extend an `open` class.

A `@no_equality()` pragma on a class, struct or union stops the compiler synthesising its `=~`, `get_hash_code` and `equals(object)`. It wins over an `@equality()` on the same class. Use it to declare equality in a `partial` or `impl` block: a block that declares any of the three for a type whose equality is synthesised is an error, because the type already has them. If a type is marked `@no_equality()` and doesn't declare `=~` anywhere, it doesn't have a `=~`.

A **static constructor**, `init() static`, runs once, before the type is first used, to initialise its static state. It doesn't take parameters and doesn't have a `self`. The runtime calls it; code never calls it directly. A class or struct can declare one as well as its instance constructors:

```ghul
class COUNTER is
    next_id: int static;

    init() static is
        next_id = 1000;
    si

    id: int;

    init() is
        id = next_id;
        next_id = next_id + 1;
    si
si
```

GHUL.md says that a method without a body is abstract. One case cannot be abstract: a method without a body that overrides a **class** method that has a body. A caller that holds the base type would still reach the override. So the compiler synthesises a body that throws `Ghul.NotImplementedException`, naming the method, so that the call does what the declaration says. This method is not a contract, so subclasses do not have to implement it. A trait's default is not this case. A class that declares a trait member again without a body removes the default, as GHUL.md describes, and the new declaration is a contract like any other.

## structs

The compiler synthesises a struct's `=~` and `get_hash_code` (see [structs](../GHUL.md#structs)) only when three conditions hold.

The first condition: the struct doesn't declare any part of the pair. Declaring any one of `=~`, `<>`, `get_hash_code`, or an `equals` that takes an `object`, opts the struct out of both. The compiler looks only at the struct's own members. So a global `=~` declared for the struct does not opt it out. The compiler still synthesises the operator, and if both exist, the compiler uses the member operator. To give a struct equality that differs from the member-by-member result, declare it on the struct itself, which opts out of synthesis. A hand-written `=~` is the author's own definition. A hand-written hash next to a synthesised operator could disagree with it, and the two must agree.

The second condition: every member that holds state is public. Private state is an implementation detail, and only its author knows whether it takes part in equality. Comparing only the public members would report two values as equal when a private member distinguishes them. So a struct with any non-public state doesn't get a synthesised `=~`, and it doesn't have a `=~` until you declare one. `protected` counts as non-public here.

The third condition: the struct is not marked `@no_equality()` (see [classes](#classes)).

A synthesised `=~` also decides how .NET compares the value, through the same `Equals` bridge that a declared operator gets. So such a struct works as a dictionary key. The hash reads what the comparison reads:

- A member that is compared element by element adds its count to the hash, because two equal sequences are different objects.
- A member whose comparison is finer than its hash doesn't add anything to the hash, so that equal values never have different hashes.

See [equality](../GHUL.md#equality).

A function literal inside a struct's instance member cannot read `self` or any of the struct's instance members. Such a read is an error at the read. A literal becomes a delegate, and a delegate's target is an object. A struct's instance member holds `self` as a pointer to the value, not as a reference to an object, so the literal doesn't have an object to capture. Copy what the literal needs into a local first. The literal then captures the local, as it captures any other local:

```ghul
struct SCALER(factor: int) is
    scale(xs: List[int]) -> Pipe[int] is
        let by = factor

        return xs |> map(x => x * by)
    si
si
```

Static members are not affected, because they don't have a `self`. A struct reached through anything other than `self` is not affected either. A local, a parameter, or a field of another object is an ordinary value, and the literal captures it.

## traits

Inheriting two *concrete* defaults for the same member from different traits is an error. The compiler does not choose one. So the implementing type must resolve the diamond by overriding the member.

Like a class, a trait is closed to other assemblies unless it has the postfix `open` modifier. A closed trait can be implemented, and derived from, only in the assembly that declares it. Implementing or deriving from it anywhere else is a compile error. With `open`, other assemblies can extend the trait. Use it when a trait exists to be implemented by other code:

```ghul
trait Displayable open is
    display(state: DISPLAY_STATE);
si
```

Inside the declaring assembly, you implement and derive from a closed trait exactly as you do an open trait. A trait imported from an assembly built before closed traits existed is treated as open.

An override or trait implementation can narrow its return type to a subtype of the overridden member's return type, as `make() -> CIRCLE` narrows `make() -> SHAPE`. It is still the override. So a caller that holds the base class or the trait calls it, and a caller that holds the narrower type gets the narrower return type. Only a reference type can narrow in this way. A value type in place of a reference type is a different representation, not a narrower type. A trait member's implementation with any other return type is an error at the member.

A class member with the same name and arguments as a member it inherits from another class, but with a return type that isn't the same or narrower, does not override the inherited member. It hides it. The new member has its own slot. A caller that holds the subclass calls the subclass's member. A caller that holds the base class calls the base class's member, even for an instance of the subclass. This looks like an override but isn't one, so the compiler reports a `hides-inherited` warning, which you can suppress on the member. A task with a result is the case that hiding exists for, in the same way that .NET's `Task<TResult>` hides the awaiter of `Task`:

```ghul
class Future is
    get_awaiter() -> TASK_AWAITER => TASK_AWAITER(self)
si

class Future[T]: Future is
    @suppress("hides-inherited")
    get_awaiter() -> TASK_AWAITER[T] => TASK_AWAITER[T](self)
si
```

Awaiting a `Future[int]` gives its `int`. Awaiting the same task through a `Future` uses the base class's awaiter, which waits for the task and discards the result, as on .NET. `super.get_awaiter()` calls the hidden member.

An override or trait implementation must keep the overridden member's optionality contract. It can strengthen the contract: a non-optional return type or property where the base member is optional, or an optional parameter where the base member's parameter is non-optional. Weakening the contract in either position is a compile error:

- Returning `T?` where the base member promises `T` would give null to callers that use the base type.
- Requiring a non-optional parameter where the base member accepts `T?` would receive null from those callers.

A property with an assign accessor is both an input and an output, so its type's optionality must match the base exactly. The equality and order operators `=~` and `<>` are the one exception for parameters. The compiler handles presence where the operator is used, and the body receives only present values. So an implementation can declare its parameter non-optional even if the overridden member declares it optional.

## unions

Exhaustiveness checking also works through a destructure. A scrutinee that can be destructured, such as a tuple or any type with a `deconstruct`, is covered when the arms cover every *combination* of values of its elements. This works as long as each element has a closed set of values of its own. The same rule applies again to a nested destructure. So four arms cover a `(bool, bool)` without an `else`. Two arms cover it when each arm leaves one element unmatched. Coverage counts combinations, not each element separately. So `when (true, _)` and `when (_, true)` together do not cover `(false, false)`. An element whose values cannot be listed (`int`, `string`, an open class hierarchy) means the whole scrutinee is not covered. So does a field that the arms only test and do not assign to a variable: `when (0): WHOLE` covers part of `WHOLE`, not all of it.

If a field's type is declared in ghūl source and could declare `=~` but doesn't, the compiler reports a `synthesized-equality-fallback` warning on the field's declaration. The union's structural equality then compares that field with the default equality comparer, not with an operator. Types that cannot declare an operator fall back without a warning: imported types, tuples, sets, maps and function types. An array or a list never falls back, because it compares element by element. Suppress the warning with `@suppress("synthesized-equality-fallback")` on a declaration or a file, or with `--suppress synthesized-equality-fallback` for the whole project.

A union can declare the traits it implements after its header, with a leading `:`, and after any primary-constructor parameters:

```ghul
trait NAMED is
    name: string;
    label() -> string => "[{name}]";
si

union COLOUR(name: string): NAMED is
    RED(..);
    GREEN(..);
    BLUE(..);
si
```

The property synthesised from the union's `name` primary parameter implements `NAMED.name`. Every variant inherits `NAMED.label`. A `NAMED` reference accepts any `COLOUR` value, and calls dispatch through the union's base class. A union can declare only traits after the `:`. It cannot declare a base class. Every trait member used through this header form must have a default, or must be a property that the union already supplies, usually through a primary parameter. This is because the union body and its variants can't contain method bodies. To give a union method implementations for a trait, use an [`impl` block](../GHUL.md#partial-and-impl-blocks).

A method or property accessor added to a union, or to one of its variants, through a [`partial` or `impl`](../GHUL.md#partial-and-impl-blocks) block must be pure: declared `pure`, or provably store-free. `pure` on a property applies only to its getter, so an assign accessor must be provably store-free. If one stores, the compiler reports an `impure-union-method` warning.

## enums

An enum marked `@Ghul.Flags()` also has the bitwise operators `&`, `|`, `^` and the unary `\`, for combining and testing flag values. The attribute is `Ghul.FlagsAttribute`, which is .NET's `System.FlagsAttribute` under its ghūl name, so `@System.Flags()` also works. Each operator takes and returns the enum's own type. You can't convert the enum to or from the underlying integer. Combining values of two different enum types is a compile error, the ordinary overload-resolution failure. An enum without the attribute doesn't have any of the four operators, because the members of an ordinal enum are not meant to be combined. So `Suit.SPADES & Suit.HEARTS` is an error, like any other undefined operator.

```ghul
@Ghul.Flags()
enum Access is
    READ = 1,
    WRITE = 2,
    EXECUTE = 4,
si

let read_write = Access.READ | Access.WRITE;

if read_write & Access.READ == Access.READ then
    write_line("can read");
fi
```

This is different from C#. In C#, `[Flags]` does not change which operators an enum has, because `&`, `|`, `^` and `~` are built into the language for every enum. In ghūl, `Ghul.Flags` enables the four operators. It also has its usual effect on `to_string()`, exactly as in C#: the default text of a combined value lists its member names (`READ, WRITE`) instead of the number. You can't name a combined value as a member (`ALL = A | B | C`), because an enum member's initializer must be a plain integer literal.

## partial and impl blocks

A `partial` block adds members to the type it names:

```ghul
class VISITOR is
    _depth: int;
    init() is _depth = 0; si
si

partial VISITOR is
    visit_expression(e: EXPRESSION) is ... si
si
```

A `partial` block doesn't have an interface clause. You declare a type's interfaces in its header. `partial` applies to classes, structs and unions. A union's body contains only variants, so `partial` is the only way to give a union methods.

An `impl` block also makes the target type implement an interface:

```ghul
trait Printer is print() -> string; si

union List[T] is
    NIL;
    CONS(head: T, tail: List[T]);
si

impl Printer for List[T] is
    print() -> string =>
        if let (head, tail): CONS = self then "{head} {tail.print()}" else "nil" fi;
si
```

The interface's type parameters are the target's own, written on the target after `for` (`impl Printer for List[T]`). Inside the body, `self` has the concrete target type, so you can match a union's variants directly. The target then implements the interface exactly as if the header declared it: a `List[T]` is accepted wherever a `Printer` is expected, and calls dispatch through the type's base class. An interface that relates a type to itself takes the target as its type argument: `impl Eq[List[T]] for List[T]`. The interface must be a trait. The target must be a type in the same assembly, because an imported type cannot be reopened. When the target is a union or a single variant, every method and property accessor in the block must be pure (see [unions](../GHUL.md#unions)).

The target of an `impl` block, and of a `partial` block, can be a qualified name: a type in a namespace (`impl Printer for Some.Namespace.TYPE`) or one union variant (`impl Printer for List.NIL`). Implementing an interface on one variant attaches it to that variant only. A value whose static type is the variant implements the interface. The union as a whole does not, unless it also implements the interface.

Inside the block, the target's own members, inherited members and type parameters are in scope first, exactly as inside the target's declaration body. Every other name resolves where the block is written: in the block's enclosing namespace and that namespace's `use` imports. This includes the target name after `for`, the interface name, the types in member headers and every name in the bodies. Names that are in scope only where the target is declared (the target's namespace siblings, and the imports of the target's own file) are not visible, unless they are also visible where the block is written. Declaration order does not matter. The block can come before its target in the same file, or be in a file compiled earlier.

### Adding members to an imported type

An imported type cannot be reopened, with one exception, which the runtime library uses. In a build with `--allow-member-injection`, a `partial` block written inside `namespace Ghul.Internal` can name a non-generic imported type:

```ghul
namespace Ghul.Internal is
    partial char is
        is_vowel: bool => "aeiou".contains(self);
        twice() -> string => "{self}{self}";
    si
si
```

Code that references the assembly can then use `is_vowel` and `twice` as members of `char`. Such a member is not stored in the imported type. It is a static of `Ghul.Internal` that takes the receiver as its first argument, named `self`. So it differs from an ordinary member:

- The block can declare only instance methods and read-only properties. A field, a stored or assignable property, a static, a constructor or a nested declaration is an error.
- The member is not virtual. It cannot override a member of the type, and it can't be overridden.
- A value-type receiver is passed by value, so the member cannot change it.
- A member with the same name and parameter types as one the type already has is an error, and so is the same member added by two blocks.
- The compiler names a few of an imported type's own members that you can replace by adding a member with the same name. On `char`, these are the static classification predicates, such as `is_digit` and `is_white_space`, and `to_upper` and `to_lower`. If the replacement is added, the type's own member is not imported, so `char.is_digit(c)` is not found and `c.is_digit` is.
- The compiler refuses a generic imported type as not supported.

Without the flag, or outside `Ghul.Internal`, a `partial` block naming an imported type is an error.

## operators

These rules add to GHUL.md's precedence table. The thread-first row lists two operators, not a first character (see [collections and pipes](../GHUL.md#collections-and-pipes)). An operator that starts with `?` has lower precedence than every level in the table. Every operator that the table does not list has precedence between shift and bitwise. Operators are left-associative, except an operator that starts with `?`, which is right-associative, so that a chain of such operators stays open to the next operator.

When the first character does not give the precedence you want, a `@precedence` pragma sets it explicitly. The pragma takes the operator and a level. The level is one of the eight levels `user-1` to `user-8`, which fall between the levels of the table, or one of the table's levels by name. The pragma before a definition covers that definition. The file-level `@@precedence` covers the rest of the file.

```ghul
@@precedence("∘", "user-8")

∘(f: (int) -> int, g: (int) -> int) -> (int) -> int => x => f(g(x));
```

An operator is an ordinary function, so its name is a value wherever a function of its type is expected. Write the name with the backtick escape, because an operator is not an identifier:

```ghul
struct N(v: int public);

⊕(a: N, b: N) -> N => N(a.v + b.v);

let totals = values |> reduce(N(0), `⊕);
```

Name a static member operator through its type, in the same way:

```ghul
struct V(x: int public) is
    +(a: V, b: V) -> V static pure => V(a.x + b.x)
si

let total = vectors |> reduce(V(0), V.`+);
```

Name a built-in operator the same way. It doesn't have a method behind it, so the compiler synthesises one that applies the operator to its parameters. Every use of the operator at that type in the function body shares this method, and the compiler builds the delegate over it once. The compiler resolves a bare spelling the same way it would resolve the written operator expression, with operands of the expected function type's parameter types. If that type takes one tuple, as it does for a combinator that takes an argument pack as one tuple, the operands have the tuple's element types. The candidates and the overload resolution are those of the expression, so the operator is never taken from any one operand's type alone: it can be a static member of the right operand's type, or declared at namespace scope. In callee position - `` `-(10, *) ``, `` `+(*, 1) `` - the call resolves the spelling as it resolves any function group, from the candidates the written arguments' types supply, and a `*` gets the type of the matching parameter of the chosen overload. Instance operators take their left operand as a receiver, so in either position you reach them with a function literal.

```ghul
let total = xs |> reduce(0, `+);                     // int.`+
let sums = [(1, 2), (3, 4)] |> map(`+);             // 3, 7
let scaled = zip(xs, ys, `*);
let compare: System.Comparison[int] = `<>;
```

A type named as a value is its constructor, and takes the same route: the compiler picks the constructor by overload resolution on the expected function type's parameter types, as it would on a call's argument types, and the synthesised function constructs the type from its parameters. A generic type binds its type arguments from those parameter types, or from the expected return type if that is settled, so `words |> map(BOX)` constructs `BOX[string]` over a `string{}`. If neither of these fixes a type argument, that is an error. Write such type arguments on the name: `BOX[int]`. If no constructor takes the tuple itself, a slot that takes an argument pack as one tuple takes a constructor of the tuple's elements, so `pairs |> map(PERSON)` constructs from each pair. A scalar's converting constructor is a value too: `xs |> map(double)`. An abstract class, a trait and a tuple don't have a constructor to take.

A built-in operator that mentions a type parameter of the enclosing function is a value at that type too, under the same rules as applying it in the body: `` `== `` is a `(T, T) -> bool` inside `same[T]`. A spelling that is derived from another operator - `<`, `<=`, `>` and `>=` from `<>`, `!=` from `==`, `!~` from `=~` - doesn't name a function.

## collections and pipes

GHUL.md describes how to dispose a sequence that holds a resource, by taking its iterator with `use`. `cursor` builds a pipe over the held iterator. `cursor` reads the iterator it is given, and does not ask the source for a new one. So an early-exit terminal on the pipe leaves the disposal to `use`:

```ghul
return cursor(use IO.File.read_lines(path).iterator) |> skip(wanted - 1) |> first()
```

The `undisposed-source` warning reports a read that can stop before the end of a resource-holding source when the source isn't held. Such a read is an early-exit terminal or stage, such as `first`, `find`, `any`, `all`, `only` or `take`, or a `for` loop whose body can `break` out of the loop or `return`. The call to the source must be the read's source, or be reached from the read's source through other pipe stages. A read to the end lets the source close itself, so the compiler doesn't warn. The compiler doesn't warn about a stage that reads all of its source before it passes anything on, such as `sort` or `reverse`, either. The warning does not follow a sequence that is first stored in a local variable, a field or anywhere else.

`undisposed-source` also reports a reader, a stream or a writer made in the argument list of a `Ghul.Pipes` function that borrows it, such as `lines`, `chars`, `bytes`, `chunks` or `write_lines`: `IO.File.open_text(path) |> lines()` without `use`. The function never disposes what it borrows. The compiler doesn't warn about a reader that arrives as a parameter, or is held in a local.

`use-escapes` reports a lazy sequence that reads a value `use` holds, if the sequence leaves the block that disposes the value: a `return` operand, an expression body, or a `yield`. The sequence is a pipe, a bare `T{}` or the `T[]` that `list()` gives. Its root is a `use E`, or a local declared with `let use`, reached through the `Ghul.Pipes` stages built on it. Read the sequence where it is made, into a collection with a constructor such as `LIST()` or `ARRAY()`, or move the `use` to the caller. `list()` does not read the sequence there: its `T[]` is filled as it is read. The warning does not follow a sequence stored in a field or captured by a function literal.

## displaying values

A type chooses how it is displayed by implementing `Ghul.Displayable`. Its one method writes the value through a `Ghul.DISPLAY_STATE`. Write a child value with `state.render(child)`, not with `$(child)`. The state holds the element limit and the values already being written, and a new call to `$` starts without them. `state.mode` is `DisplayMode.CLEAN` if the text is for `$`, or `DisplayMode.DETAILED` if it is for `inspect`:

```ghul
use Ghul

class SCORE(points: int): Displayable is
    display(state: DISPLAY_STATE) is
        state.append("[")
        state.render(points)
        state.append(if state.mode == DisplayMode.DETAILED then " points]" else "]" fi)
    si
si

$(SCORE(3))                       // [3]
inspect(SCORE(3))                 // [3 points]
```

You can also construct a `DISPLAY_STATE` directly, with a mode and a different element limit, and write into it. `DISPLAY_STATE(DisplayMode.CLEAN, 3)` writes `[1, 2, 3, 4, 5]` as `[1, 2, 3, ...]`. Read the text with `to_string()`.

`Displayable` changes the text that `$` and `inspect` produce for a value. `Ghul.Renderable` provides the same value in other media, such as an image, which a host such as a notebook can show instead of the text. Its `representations()` gives each representation as a MIME type and its content, best first. The host chooses which MIME types it shows, and the text that `$` writes is the fallback. A host that shows output in a web page does not insert `text/html` or `image/svg+xml` from a value into its own document.

## diagnostics as JSON

`--json-diagnostics` makes the compiler write each diagnostic to standard error as one JSON object on a line of its own, for a program that reads diagnostics rather than showing them. A message that spans several lines stays on one line, because JSON escapes the line breaks. The compiler still writes other lines to standard error, such as its own failures, so a reader should skip a line that doesn't start with `{`.

```json
{"path":"cell-3.ghul","start_line":1,"start_column":8,"end_line":1,"end_column":14,"severity":"error","code":"no-matching-overload","message":"no static overload found for 'square(string)', tried 'square(n: int) -> int'","related":[]}
```

Each object has these fields:

- `path`: the source file, as the compiler was given it.
- `start_line`, `start_column`: the line and column the diagnostic starts at, both counted from 1.
- `end_line`, `end_column`: the line and column it ends at. The end column is one past the last character.
- `severity`: `error`, `warning` or `info`.
- `code`: the diagnostic's slug, such as `redundant-unwrap`, which `--suppress` and `@suppress` take. It is `null` for a diagnostic that doesn't have one.
- `message`: the text the compiler shows.
- `related`: other places the diagnostic refers to, such as an earlier declaration. Each has a `message` and the same position fields: `path`, `start_line`, `start_column`, `end_line` and `end_column`. The list is empty if there aren't any.

A later compiler can add fields, so a reader should ignore a field it doesn't know.
