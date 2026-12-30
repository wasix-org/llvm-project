## Based on lld/test/ELF/dynamic-list.s and lld/test/ELF/export-dynamic-symbol.s

# RUN: rm -rf %t && split-file %s %t && cd %t
# RUN: llvm-mc -filetype=obj -triple=wasm32-unknown-unknown -mattr=+exception-handling a.s -o a.o
# RUN: llvm-mc -filetype=obj -triple=wasm32-unknown-unknown main.s -o main.o

## --dynamic-list implies -Bsymbolic. References to the symbols in the list, also
## direct calls, go through an import.
# RUN: wasm-ld -s --experimental-pic -shared --dynamic-list a.list a.o -o 1.so
# RUN: obj2yaml 1.so | FileCheck %s --check-prefixes=IMPORT,LIST

## It does so even if -Bsymbolic-non-weak is given, as in the ELF linker.
# RUN: wasm-ld -s --experimental-pic -shared --dynamic-list=a.list -Bsymbolic-non-weak a.o -o 2.so
# RUN: cmp 1.so 2.so

## --export-dynamic-symbol-list doesn't imply -Bsymbolic, but takes precedence
## over it.
# RUN: wasm-ld -s --experimental-pic -shared --export-dynamic-symbol-list=a.list -Bsymbolic a.o -o 3.so
# RUN: cmp 1.so 3.so
# RUN: wasm-ld -s --experimental-pic -shared --export-dynamic-symbol-list=a.list -Bsymbolic-non-weak a.o -o 4.so
# RUN: obj2yaml 4.so | FileCheck %s --check-prefixes=IMPORT,NONWEAK
# RUN: wasm-ld -s --experimental-pic -shared --export-dynamic-symbol=foo --export-dynamic-symbol 'ba[r]' -Bsymbolic-non-weak a.o -o 5.so
# RUN: cmp 4.so 5.so

# IMPORT:       - Type:            IMPORT
# IMPORT-NOT:       Field:           own
# IMPORT-NOT:       Field:           hidden
# IMPORT:           Field:           foo
# IMPORT-NEXT:      Kind:            FUNCTION
# IMPORT-NOT:       Field:           own
# IMPORT-NOT:       Field:           hidden
# IMPORT:         - Module:          GOT.func
# IMPORT-NEXT:      Field:           foo
# IMPORT:         - Module:          GOT.mem
# IMPORT-NEXT:      Field:           bar
# LIST-NOT:       - Module:          GOT.mem
# NONWEAK:        - Module:          GOT.mem
# NONWEAK-NEXT:     Field:           weak
# IMPORT:       - Type:            FUNCTION

## A pattern doesn't match the linker's own symbols, and references to tags don't
## go through an import.
# RUN: wasm-ld -s --experimental-pic -shared '--export-dynamic-symbol=*' a.o -o all.so
# RUN: obj2yaml all.so | FileCheck %s --check-prefix=ALL
# ALL:       - Type:            IMPORT
# ALL-NOT:       Field:           {{__wasm_call_ctors|tag|hidden}}
# ALL:           Field:           foo
# ALL-NOT:       Field:           {{__wasm_call_ctors|tag|hidden}}
# ALL:       - Type:            FUNCTION
# ALL:       - Type:            EXPORT
# ALL:         - Name:            tag

## The symbols are exported, unlike the others with --no-export-dynamic.
# RUN: wasm-ld -s --experimental-pic -shared --no-export-dynamic --dynamic-list=a.list a.o -o 6.so
# RUN: obj2yaml 6.so | FileCheck %s --check-prefix=EXPORT
# EXPORT:       - Type:            EXPORT
# EXPORT-NOT:     - Name:            {{own|hidden}}
# EXPORT:         - Name:            foo
# EXPORT-NOT:     - Name:            {{own|hidden}}
# EXPORT:         - Name:            bar
# EXPORT-NOT:     - Name:            {{own|hidden}}
# EXPORT:       - Type:            CODE

## An executable exports the symbols in the list, but doesn't import them.
# RUN: wasm-ld -s --dynamic-list=a.list main.o a.o -o main.wasm
# RUN: obj2yaml main.wasm | FileCheck %s --check-prefixes=EXPORT,EXE
# RUN: wasm-ld -s --export-dynamic-symbol='[fb]*' main.o a.o -o main2.wasm
# RUN: cmp main.wasm main2.wasm
# EXE-NOT:      - Type:            IMPORT

## The syntax is that of the ELF linkers.
# RUN: wasm-ld -s --experimental-pic -shared --dynamic-list=syntax.list a.o -o 7.so
# RUN: cmp 1.so 7.so
# RUN: echo '{ foo; bar }' > err1.list
# RUN: not wasm-ld --dynamic-list=err1.list main.o a.o -o /dev/null 2>&1 | FileCheck %s --check-prefix=ERR1
# ERR1: error: err1.list: ; expected, but got }
# RUN: echo 'foo' > err2.list
# RUN: not wasm-ld --dynamic-list=err2.list main.o a.o -o /dev/null 2>&1 | FileCheck %s --check-prefix=ERR2
# ERR2: error: err2.list: { expected, but got foo
# RUN: echo '{ foo; ' > err3.list
# RUN: not wasm-ld --dynamic-list=err3.list main.o a.o -o /dev/null 2>&1 | FileCheck %s --check-prefix=ERR3
# ERR3: error: err3.list: } expected, but got EOF
# RUN: echo '{ foo; }; bar;' > err4.list
# RUN: not wasm-ld --dynamic-list=err4.list main.o a.o -o /dev/null 2>&1 | FileCheck %s --check-prefix=ERR4
# ERR4: error: err4.list: EOF expected, but got bar
# RUN: echo '{ extern "C++" { foo; }; };' > err5.list
# RUN: not wasm-ld --dynamic-list=err5.list main.o a.o -o /dev/null 2>&1 | FileCheck %s --check-prefix=ERR5
# ERR5: error: err5.list: ; expected, but got "C++"
# RUN: not wasm-ld --dynamic-list=none.list main.o a.o -o /dev/null 2>&1 | FileCheck %s --check-prefix=ERR6
# ERR6: error: cannot open none.list

#--- a.list
{ foo; bar; hidden; undefined; };
#--- syntax.list
# A comment
{
  /* another; */
  "foo";ba?; # one more
};
#--- main.s
.globl _start
_start:
  .functype _start () -> ()
  end_function
#--- a.s
.globl foo
foo:
  .functype foo () -> ()
  end_function

.globl own
own:
  .functype own () -> ()
  end_function

.hidden hidden
.globl hidden
hidden:
  .functype hidden () -> ()
  end_function

.globl own_use
own_use:
  .functype own_use () -> (i32, i32, i32, i32)
  call foo
  call own
  call hidden
  global.get foo@GOT
  global.get own@GOT
  global.get bar@GOT
  global.get weak@GOT
  end_function

.tagtype tag i32
.globl tag
tag:

.globl throw
throw:
  .functype throw (i32) -> ()
  local.get 0
  throw tag
  end_function

.globl bar
.section .data.bar,"",@
bar:
  .int32 1
.size bar, 4

.weak weak
.section .data.weak,"",@
weak:
  .int32 2
.size weak, 4
