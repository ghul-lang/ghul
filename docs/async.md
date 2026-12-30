# ghūl: asynchronous code

Read this file when you are writing a coroutine library or a custom task type. It continues sections of [GHUL.md](../GHUL.md), the language reference, under the same headings. GHUL.md is loaded with every session. This file is not.

## asynchronous code

The operand of `await` does not have to be a task. `await` accepts any value that follows .NET's awaiter pattern. Such a value's type has a parameterless `get_awaiter()`. The result of `get_awaiter()` must:

- have a `bool` property `is_completed`
- have a parameterless `get_result()`
- implement `Concurrency.NotifyCompletion` or `Concurrency.CriticalNotifyCompletion`

The `await` expression has the type that `get_result` returns, which can be void. `System.Threading.Tasks.ValueTask[T]`, `Concurrency.Future.yield()` and `task.configure_await(false)` all follow the pattern. A type written in ghūl can follow it too. For example, a struct awaitable that gives its continuation to a scheduler implements cooperative multitasking without allocating a task for each suspension:

```ghul
use Concurrency.CriticalNotifyCompletion;

struct PAUSE: CriticalNotifyCompletion is
    _ready: Collections.Queue[() -> void];

    init(ready: Collections.Queue[() -> void]) is _ready = ready; si

    get_awaiter() -> PAUSE => self;
    is_completed: bool => false;
    get_result() is si
    on_completed(continuation: () -> void) is _ready.enqueue(continuation); si
    unsafe_on_completed(continuation: () -> void) is _ready.enqueue(continuation); si
si
```

An `await` on a value that does not follow the pattern is an error, and the error names the first missing member.

The return type of an asynchronous function does not have to be `Concurrency.Future` or `Concurrency.Future[T]` either. Any type with `Concurrency.AsyncMethodBuilderAttribute` is a *task-like* return type. The attribute names a builder type, and the compiler uses that builder instead of the Task builder. `System.Threading.Tasks.ValueTask[T]` and `ValueTask` work this way. So does a type declared in ghūl source. A library uses this to give its coroutines their own return type, instead of a Task:

```ghul
@Concurrency.AsyncMethodBuilder(typeof(COROUTINE_BUILDER))
class COROUTINE[T] is
    value: T public;

    init() is si
si
```

A builder written in ghūl declares its members with their ghūl names:

- a static `create()`
- a `start` that takes the state machine by reference and calls its `move_next`
- a readable `task` property that returns the task-like value
- a `set_result` that takes the result, or doesn't take a parameter for a task-like type without a result
- a `set_exception` that takes a `Ghul.Exception`
- `await_on_completed` and `await_unsafe_on_completed`, each taking the awaiter by reference

.NET's own builders have the same members.

An `async` function declared `-> COROUTINE[int]` awaits, suspends and returns a bare `int` exactly as a `Concurrency.Future[int]` function does. A generic task-like type has exactly one type parameter, and it is the result type, as for `Task` and `ValueTask`. A non-generic task-like type doesn't have a result. These are errors, reported at the function that returns the task-like type:

- a builder that does not declare one of the required members
- a builder member that does not take the by-reference parameter that the compiler passes
- a return type that is not a task-like type

A function literal is asynchronous under the same rules:

- A literal that declares a task-like return type uses that type's builder, as a named function does.
- A literal that doesn't declare a return type takes its task-like type from the slot it goes into: a typed local variable, a parameter or a return. When the slot leaves the result type open, as `spawn[T](body: () -> COROUTINE[T])` does, the compiler infers the result type from the body's returns.
- When several overloads take the same number of arguments, the compiler chooses one by the body. A body that produces a value goes to a parameter whose task-like type has a result. A body that doesn't produce a value goes to a parameter whose task-like type doesn't have a result.
- A literal without any of this information returns `Concurrency.Future` or `Concurrency.Future[T]`.

```ghul
let tick = (name: string) -> COROUTINE is
    write_line("{name} before");
    await scheduler.pause();
    write_line("{name} after");
si;

let handle = scheduler.spawn(s is
    await s.pause();
    return 42;
si);                                   // COROUTINE[int], through spawn[T]
```

An asynchronous function whose return type doesn't have a result (`Concurrency.Future`, or a task-like type without a type argument) completes when its body reaches the end. So it doesn't need a `return`, and the compiler doesn't give a `definite-return` warning without one. The compiler still gives the warning for an asynchronous function whose return type has a result, as it does for any function that returns a value. This applies whether or not the body awaits, because the declaration alone makes the function asynchronous. A bare `return;` returns the same completed result. A `Concurrency.Future` function completes through `Concurrency.Future.completed_task`. A task-like type declared in source completes through its builder, and the compiler calls the builder's members directly.

You can use `await` in the body of a `for` or `while` loop, and a `return` in such a body returns from the function through the loop. A `try`, `catch` or `finally` around code that awaits works as expected, including a `return` inside the `try`. An `await` inside a `catch` or `finally` *handler* is not yet supported. Reading `.result` on a returned task that faulted throws a `System.AggregateException`.

## time limits and cancellation

To give asynchronous code a time limit, pass it to `Concurrency.timeout` as a function that returns a future. If the time runs out first, `timeout` cancels the code. You get a `Result` that has the code's own result, or a `Concurrency.TimedOut`.

```ghul
use default

slow() -> Concurrency.Future[int] is
    await Concurrency.sleep(5000)
    return 42
si

let result = await Concurrency.timeout(100, () => slow())

case result
when ok: Ghul.Result.OK[int, Concurrency.TimedOut] then write_line("{ok.value}")
when failed: Ghul.Result.ERROR[int, Concurrency.TimedOut] then write_line("{failed.error}")
esac

// timed out after 100 ms
```

If the function already returns a `Result` that can hold an `IO.Error`, as the operations in `Net` and `Process` do, `timeout` returns that same `Result` type. The error is `IO.Error.TIME_LIMIT` if the time ran out, so you have one error to check for and not two.

To cancel code yourself, run it in a `Concurrency.Scope`, and call the scope's `cancel()`. You can call it from any thread. `run` returns a `Result` with a `Concurrency.Cancelled` as its error.

```ghul
use default

work() -> Concurrency.Future is
    try
        do
            write_line("working")
            await Concurrency.sleep(1000)
        od
    finally
        write_line("tidying up")
    yrt
si

let scope = Concurrency.Scope()
let running = scope.run(() => work())

await Concurrency.sleep(100)
scope.cancel()

if !(await running)? then
    write_line("cancelled")
fi

// working
// tidying up
// cancelled
```

The rules are the same for a scope and for a time limit:

- Every wait inside the scope throws a `Concurrency.CancelledException`. It leaves the functions that are waiting in the same way as any other exception, so their `finally` clauses run and their `use` variables are disposed.
- If the code catches the exception and carries on, its next wait throws again.
- The compiler doesn't add checks to code that computes without waiting, so cancelling doesn't interrupt it. It carries on until its next wait.
- `run` and `timeout` don't complete until the code has ended. When you have their result, everything that you awaited in the scope has ended.
- A scope also cancels the scopes and time limits inside it.
- If you cancel `Process.run`, the runtime kills the program and everything that it started.

A scope can't cancel a wait for a future that your own code completes, such as a `Completer`'s. Pass the future to `Concurrency.cancellable` to make a wait that it can cancel. Only the wait ends: whatever was going to complete the future carries on.

```ghul
use default

let answer = Concurrency.Completer[string]()

let result = await Concurrency.timeout(100, () => Concurrency.cancellable(answer.task))

write_line(if result? then result! else "no answer" fi)    // no answer
```

`Concurrency.detach(future)` doesn't take a future out of its scope, so cancelling the scope cancels it too. To start something that outlives the scope, pass `detach` a function: `Concurrency.detach(() => save(document))`.

## asynchronous entry points

If top-level statements use `await` outside any function or function literal they contain, the compiler makes them into an entry function that returns `Concurrency.Future`. An `entry` function written to return `Concurrency.Future` or `Concurrency.Future[int]` is asynchronous in the same way. In either case the compiler synthesises the program's real entry point beside it, a private `_entry` taking no parameters or one `ARRAY[string]`, whose body is `Concurrency.run(() => entry(args, env))`. `run` drives the thread's event loop until the future completes. Then it returns the future's result or throws what the future threw. For a `Concurrency.Future[int]`, the result is the exit status. That behaves the same on every target: the program's output is in the order its awaits resume, an exception that escapes is an unhandled exception, with exit status 134, and the `int` an entry returns is the exit status.

An asynchronous `entry` takes the parameters any `entry` takes, `string[]` or `ARRAY[string]` and `Ghul.Environment`, in either order. The compiler decides that an `entry` is asynchronous from its declaration, before it knows any types, so it recognises the return type by name: `Concurrency.Future` or `Concurrency.Future[int]` written in full, or `Future` named through a `use` of `Concurrency`, of `Concurrency.Future`, or an alias for it. Another task-like type, such as `System.Threading.Tasks.ValueTask`, is not recognised, and the entry is rejected for its return type. A `Concurrency.Future[T]` whose `T` is not `int` is rejected as `the task's result type is neither int nor void`.

Top-level statements don't return a value, asynchronous or not, so a `return` among them doesn't take a value. A cell of a REPL or a session (`--submission`, `--cells`, `--session`, `--cell-link`) cannot `await` at the top level: the session runs a cell and takes the value of its final expression synchronously. The error is reported at the first `await`. Asynchronous code still runs to completion inside a cell through `Concurrency.run(() => ...)`.
