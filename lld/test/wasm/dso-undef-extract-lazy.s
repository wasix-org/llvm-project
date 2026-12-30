## An executable exports the symbols that the shared libraries it is linked
## against refer to, and archive members are extracted to define them.
## Based on lld/test/ELF/dso-undef-extract-lazy.s

# RUN: rm -rf %t && split-file %s %t && cd %t
# RUN: llvm-mc -filetype=obj -triple=wasm32-unknown-unknown main.s -o main.o
# RUN: llvm-mc -filetype=obj -triple=wasm32-unknown-unknown lazy.s -o lazy.o
# RUN: llvm-ar rc lazy.a lazy.o
# RUN: llvm-mc -filetype=obj -triple=wasm32-unknown-unknown lib.s -o lib.o
# RUN: wasm-ld --experimental-pic -shared --unresolved-symbols=import-dynamic lib.o -o lib.so

# RUN: wasm-ld -Bdynamic main.o lib.so lazy.a -o main.wasm
# RUN: obj2yaml main.wasm | FileCheck %s
# RUN: wasm-ld --experimental-pic -pie main.o lib.so lazy.a -o pie.wasm
# RUN: obj2yaml pie.wasm | FileCheck %s

# CHECK:       - Type:            EXPORT
# CHECK-NEXT:    Exports:
# CHECK-NOT:       - Name:            {{unused|__stack_pointer|missing}}
# CHECK:           - Name:            called
# CHECK-NEXT:        Kind:            FUNCTION
# CHECK-NOT:       - Name:            {{unused|__stack_pointer|missing}}
# CHECK:           - Name:            data
# CHECK-NEXT:        Kind:            GLOBAL
# CHECK-NOT:       - Name:            {{unused|__stack_pointer|missing}}
# CHECK:           - Name:            in_archive
# CHECK-NEXT:        Kind:            FUNCTION
# CHECK-NOT:       - Name:            {{unused|__stack_pointer|missing}}
# CHECK:       - Type:

## A weak reference exports a symbol, but does not extract an archive member.
## Neither does one to a weak symbol that the library itself defines.
# RUN: llvm-mc -filetype=obj -triple=wasm32-unknown-unknown weak.s -o weak.o
# RUN: wasm-ld --experimental-pic -shared --unresolved-symbols=import-dynamic weak.o -o weak.so
# RUN: wasm-ld -Bdynamic main.o weak.so lazy.a -o weak.wasm
# RUN: obj2yaml weak.wasm | FileCheck %s --check-prefix=WEAK
# WEAK-NOT:        - Name:            in_archive
# WEAK:            - Name:            called
# WEAK-NOT:        - Name:            in_archive

## A hidden symbol is not exported, which is an error.
# RUN: llvm-mc -filetype=obj -triple=wasm32-unknown-unknown hidden.s -o hidden.o
# RUN: llvm-ar rc hidden.a hidden.o
# RUN: not wasm-ld -Bdynamic main.o hidden.o lib.so -o /dev/null 2>&1 | FileCheck %s --check-prefix=HIDDEN
# RUN: not wasm-ld --experimental-pic -pie main.o lib.so hidden.a lazy.a -o /dev/null 2>&1 | FileCheck %s --check-prefix=HIDDEN
# HIDDEN-NOT: error:
# HIDDEN:     error: non-exported symbol 'in_archive' in '{{.*}}hidden.o{{.*}}' is referenced by DSO 'lib.so'
# HIDDEN-NOT: error:

## It isn't if the reference is weak, if another library has a definition or may
## have one, or if the symbol is exported explicitly.
# RUN: wasm-ld -Bdynamic main.o hidden.o weak.so -o weak-hidden.wasm
# RUN: obj2yaml weak-hidden.wasm | FileCheck %s --check-prefix=WEAK
# RUN: wasm-ld --experimental-pic -shared lazy.o -o def.so
# RUN: wasm-ld -Bdynamic main.o hidden.o lib.so def.so -o def.wasm
# RUN: obj2yaml def.wasm | FileCheck %s --check-prefix=WEAK
# RUN: wasm-ld --experimental-pic -shared --unresolved-symbols=import-dynamic lib.o def.so -o needs.so
# RUN: wasm-ld -Bdynamic main.o hidden.o needs.so -o needs.wasm
# RUN: obj2yaml needs.wasm | FileCheck %s --check-prefix=WEAK
# RUN: wasm-ld -Bdynamic main.o hidden.o lib.so --export=in_archive -o explicit.wasm
# RUN: obj2yaml explicit.wasm | FileCheck %s

## Without the library, nothing but the entry point and memory is exported.
# RUN: wasm-ld main.o lazy.a -o static.wasm
# RUN: obj2yaml static.wasm | FileCheck %s --check-prefix=STATIC
# STATIC-NOT:      - Name:            {{called|data|in_archive|unused}}

#--- main.s
.globl _start
_start:
  .functype _start () -> ()
  end_function

.globl called
called:
  .functype called () -> ()
  end_function

.globl unused
unused:
  .functype unused () -> ()
  end_function

.globl data
.section .data.data,"",@
data:
  .int32 1
.size data, 4
#--- lazy.s
.globl in_archive
in_archive:
  .functype in_archive () -> ()
  end_function
#--- hidden.s
.hidden in_archive
.globl in_archive
in_archive:
  .functype in_archive () -> ()
  end_function
#--- weak.s
.functype in_archive () -> ()
.functype called () -> ()
.weak in_archive

.weak own
own:
  .functype own () -> ()
  end_function

.globl lib
lib:
  .functype lib () -> (i32)
  call own
  call called
  global.get in_archive@GOT
  end_function
#--- lib.s
.functype called () -> ()
.functype in_archive () -> ()
.functype missing () -> ()
.globaltype __stack_pointer, i32

.globl lib
lib:
  .functype lib () -> (i32, i32, i32)
  call called
  call missing
  global.get __stack_pointer
  global.get in_archive@GOT
  global.get data@GOT
  end_function
