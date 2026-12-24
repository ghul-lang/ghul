# x86-64 code generator

Compiles functions of the LLVM module model in `../llvm` to x86-64 machine
code for Linux, and writes them as an ELF object. It doesn't use any part of LLVM.
The compiler uses LLVM unless you pass `--x86-codegen`. With that option LLVM
still writes the program's data and links it. With `--x86-no-llvm` this
library writes the data too, and `ghul-link` links the program.

## The files

- `registers.ghul` - registers, conditions and opcode numbers.
- `byte_buffer.ghul` - little-endian bytes under construction.
- `assembler.ghul` - `ASSEMBLER`, a method per instruction, with labels and
  references the linker fills in.
- `layout.ghul` - `LAYOUT`, sizes, alignments and field offsets.
- `machine_instruction.ghul`, `machine_function.ghul` - the machine IR:
  instructions, blocks and the parts of the stack frame.
- `reachability.ghul` - `REACHABILITY`, which removes the functions and globals
  nothing in the program can reach from an LLVM module.
- `no_allocate.ghul` - `NO_ALLOCATE`, which checks functions marked
  `@no_allocate()`, and has them stop the program if a check fails.
- `collector_support.ghul` - `COLLECTOR_SUPPORT`, the functions through which
  the core library's collector finds the program's globals and stack.
- `inliner.ghul` - `INLINER`, which replaces calls to small functions with
  their bodies, throughout an LLVM module.
- `simplifier.ghul` - `SIMPLIFIER`, which removes locals whose value is
  known, folds constants and copies short tests to where they are reached from.
- `if_converter.ghul` - `IF_CONVERTER`, which the simplifier uses to replace a
  branch around a little arithmetic with conditional moves.
- `field_values.ghul` - `FIELD_VALUES`, which the simplifier uses to read a
  field again only if what it holds could have changed.
- `promotion.ghul` - `PROMOTION`, which finds the `alloca`s that can be
  registers.
- `instruction_selector.ghul` - `INSTRUCTION_SELECTOR`, an LLVM function to
  machine instructions over virtual registers.
- `liveness.ghul` - `LIVENESS`, the registers live at each point.
- `graph_allocator.ghul` - `GRAPH_ALLOCATOR`, virtual registers to real ones.
- `spill_allocator.ghul` - `SPILL_ALLOCATOR`, the same with every value in
  memory, to tell whether a mistake is in the other allocator or elsewhere.
- `emitter.ghul` - `EMITTER`, the prologue, the frame and the encoding.
- `code_generator.ghul` - `CODE_GENERATOR`, which runs those for a function.
- `data_writer.ghul` - `DATA_WRITER`, a module's globals as bytes and the
  addresses the linker fills in.
- `elf_object.ghul` - `ELF_OBJECT`, the object file and its unwind tables.

## How code is generated

Each LLVM value becomes a virtual register, and an integer narrower than 64
bits is kept with the bits above it clear. `Operands` lists the registers each
machine instruction reads and writes, those it uses implicitly included, so an
allocator only has to understand registers, not instructions.

`REACHABILITY` runs before anything else, and again after inlining, when the
module no longer calls some of its functions.

`NO_ALLOCATE` runs before inlining. A function called from both marked code
and other code is copied, so that a failed check stops the program in one copy
and throws in the other. Marked code goes in a section of its own, `ghul_no_allocate`,
which the runtime uses to detect a fault in it.

With `--optimise 1` or more, `INLINER` and `SIMPLIFIER` first rework the LLVM
functions. They run before any function is compiled, so with `--x86-alternate`
LLVM gets the reworked functions too.

`GRAPH_ALLOCATOR` colors a graph of the registers that are live at the same
time, joining the two sides of a copy if it can, as George and Appel
describe in "Iterated Register Coalescing" (1996). A value live across a call
gets a register the callee keeps, or goes to the stack.

`SPILL_ALLOCATOR` gives every virtual register 8 bytes of the stack frame,
loads operands into r10 and r11, or xmm14 and xmm15, before each instruction
and stores the result after it.

A struct is one virtual register for each scalar in it. Arguments and results
are passed as LLVM passes them, each scalar on its own, because LLVM can have
compiled the other side of a call. A function returns up to three integers in rax,
rdx and rcx, and up to four floating point values in xmm0, xmm1 and the x87
stack; a result of more than that goes through memory.

A call whose exceptions the function handles names its handler's block, and
`ELF_OBJECT` writes those calls to a table for ghūl's personality function to
search.

A pointer live across a call is on the stack or in a register the callee
keeps, and both collectors scan the stack. A function that calls
`$ghul_stack_low`, as the core library's collector does, saves every register
a call preserves, so those are on the stack too. A call to `$ghul_thread_cells`, which gives that
collector its memory for the running thread, is compiled as a load of the
runtime's thread-local variable. Every function keeps a
frame pointer and saves registers straight after setting it, so one fixed
description per function is enough for an exception to unwind through it.

## What it can't compile

`CODE_GENERATOR.compile` throws `UnsupportedException`, naming the reason, for
a function that uses vector or half precision values. It doesn't write line
numbers, so backtraces and debuggers can't show them for the code it compiles. With `--x86-codegen` the
llvm back end reports those functions as an error. With `--x86-allow-llvm`,
which is for debugging the generator, it gives them to LLVM, links the two
together and lists them in `<output>.x86.log`.

## Tests

- `dotnet run --project x86/tests` tests the parts on their own.
- `ghul-test --config x86 integration-tests` builds the integration tests for
  llvm with this generator, using the native compiler in `hosts/llvm/`.
- `ghul-test --config x86-optimised integration-tests` does the same with
  inlining and simplification.
- `ghul-test --config x86-no-llvm integration-tests` does the same again with
  the data and the link done without LLVM. The weekly run does this.
- `ghul-test --config x86-collector collector-tests` runs the collector tests
  built that way with the core library's own collector. Run them again with
  `COLLECT_EVERY=1`. The weekly run does both.
- `ghul-test --config x86-alternate integration-tests` does the same with every
  second function left to LLVM. This tests the calls between the two.

To find a function that is compiled wrongly, give the compiler
`--x86-functions <first>-<last>` and halve the range. `<output>.x86.log` has
the number of functions, and lists those in the range.
