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
