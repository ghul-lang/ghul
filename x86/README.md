# x86-64 code generator

Compiles functions of the LLVM module model in `../llvm` to x86-64 machine
code for Linux, and writes them as an ELF object. No part of LLVM is used.
It is experimental, and nothing uses it unless `--x86-codegen` is given.

## The files

- `registers.ghul` - registers, conditions and opcode numbers.
- `byte_buffer.ghul` - little-endian bytes under construction.
- `assembler.ghul` - `ASSEMBLER`, a method per instruction, with labels and
  references the linker fills in.
- `layout.ghul` - `LAYOUT`, sizes, alignments and field offsets.
- `code_generator.ghul` - `CODE_GENERATOR`, one function at a time.
- `elf_object.ghul` - `ELF_OBJECT`, the object file and its unwind tables.

## How code is generated

There is no register allocation. Every value has 8 bytes of the stack frame;
an instruction loads its operands into rax, rcx and rdx and stores its result.
A slot keeps an integer narrower than 64 bits with the bits above it clear.

Pointers are therefore always on the stack across a call, where the
conservative collector finds them. Every function keeps a frame pointer, so one
fixed description per function is enough for an exception to unwind through it.

## What it leaves to LLVM

`CODE_GENERATOR.compile` throws `UnsupportedException`, naming the reason, for
a function that uses floating point, struct or vector values, exception
handlers, `cmpxchg` or `atomicrmw`. With `--x86-codegen` the llvm back end
gives those functions to LLVM and links the two together. It lists them in
`<output>.x86.log`.

## Tests

- `dotnet run --project x86/tests` checks instruction encodings.
- `ghul-test --config x86 integration-tests` builds the integration tests for
  llvm with this generator, using the native compiler in `hosts/llvm/`.
