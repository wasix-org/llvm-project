## -Bsymbolic-non-weak binds references to non-weak symbols to the definitions
## in the library, and leaves the weak ones to the dynamic linker.

# RUN: llvm-mc -filetype=obj -triple=wasm32-unknown-unknown %s -o %t.o

# RUN: wasm-ld --no-entry -Bsymbolic-non-weak %t.o -o %t.wasm 2>&1 | FileCheck --check-prefix=WARN %s
# WARN: warning: -Bsymbolic-non-weak is only meaningful when combined with -shared

# RUN: wasm-ld -s --experimental-pic -shared -Bsymbolic-non-weak %t.o -o %t.so
# RUN: obj2yaml %t.so | FileCheck %s

## The last of the options wins.
# RUN: wasm-ld -s --experimental-pic -shared -Bsymbolic -Bsymbolic-non-weak %t.o -o %t1.so
# RUN: cmp %t.so %t1.so
# RUN: wasm-ld -s --experimental-pic -shared -Bsymbolic-non-weak -Bsymbolic %t.o -o %t2.so
# RUN: obj2yaml %t2.so | FileCheck --check-prefix=SYMBOLIC %s
# RUN: wasm-ld -s --experimental-pic -shared -Bsymbolic-non-weak -Bno-symbolic %t.o -o %t3.so
# RUN: wasm-ld -s --experimental-pic -shared %t.o -o %t4.so
# RUN: cmp %t3.so %t4.so

# CHECK:      - Type:            IMPORT
# CHECK-NOT:      Field:           {{func|data}}{{$}}
# CHECK:          Field:           weak_func
# CHECK-NEXT:     Kind:            FUNCTION
# CHECK-NOT:      Field:           {{func|data}}{{$}}
# CHECK:        - Module:          GOT.func
# CHECK-NEXT:     Field:           weak_func
# CHECK-NOT:      Field:           {{func|data}}{{$}}
# CHECK:        - Module:          GOT.mem
# CHECK-NEXT:     Field:           weak_data
# CHECK-NOT:      Field:           {{func|data}}{{$}}
# CHECK:      - Type:            FUNCTION

# SYMBOLIC:      - Type:            IMPORT
# SYMBOLIC-NOT:    - Module:          GOT.
# SYMBOLIC:      - Type:            FUNCTION

.globl func
func:
  .functype func () -> ()
  end_function

.weak weak_func
weak_func:
  .functype weak_func () -> ()
  end_function

.globl use
use:
  .functype use () -> (i32, i32, i32, i32)
  call func
  call weak_func
  global.get func@GOT
  global.get weak_func@GOT
  global.get data@GOT
  global.get weak_data@GOT
  end_function

.globl data
.section .data.data,"",@
data:
  .int32 1
.size data, 4

.weak weak_data
.section .data.weak_data,"",@
weak_data:
  .int32 2
.size weak_data, 4
