# x86-64 code generator

Compiles functions of the LLVM module model in `../llvm` to x86-64 machine
code for Linux, and writes them as an ELF object. No part of LLVM is used.
It is experimental, and the compiler only uses it if you pass `--x86-codegen`.

## The files

- `registers.ghul` - registers, conditions and opcode numbers.
- `byte_buffer.ghul` - little-endian bytes under construction.
- `assembler.ghul` - `ASSEMBLER`, a method per instruction, with labels and
  references the linker fills in.
- `layout.ghul` - `LAYOUT`, sizes, alignments and field offsets.
- `machine_instruction.ghul`, `machine_function.ghul` - the machine IR:
  instructions, blocks and the parts of the stack frame.
- `instruction_selector.ghul` - `INSTRUCTION_SELECTOR`, an LLVM function to
  machine instructions over virtual registers.
- `spill_allocator.ghul` - `SPILL_ALLOCATOR`, virtual registers to real ones.
- `emitter.ghul` - `EMITTER`, the prologue, the frame and the encoding.
- `code_generator.ghul` - `CODE_GENERATOR`, which runs those for a function.
- `elf_object.ghul` - `ELF_OBJECT`, the object file and its unwind tables.

## How code is generated

Each LLVM value becomes a virtual register, and an integer narrower than 64
bits is kept with the bits above it clear. `Operands` lists the registers each
machine instruction reads and writes, those it uses implicitly included, so an
allocator only has to understand registers, not instructions.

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

Pointers are always on the stack across a call, where the conservative
collector finds them. Every function keeps a frame pointer, so one
fixed description per function is enough for an exception to unwind through it.

## What it leaves to LLVM

`CODE_GENERATOR.compile` throws `UnsupportedException`, naming the reason, for
a function that uses vector or half precision values. With `--x86-codegen` the
llvm back end gives those functions to LLVM and links the two together. It
lists them in `<output>.x86.log`.

## Tests

- `dotnet run --project x86/tests` tests the parts on their own.
- `ghul-test --config x86 integration-tests` builds the integration tests for
  llvm with this generator, using the native compiler in `hosts/llvm/`.
- `ghul-test --config x86-alternate integration-tests` does the same with every
  second function left to LLVM. This tests the calls between the two.
