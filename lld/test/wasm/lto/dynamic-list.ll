; RUN: llvm-as %s -o %t.o
; RUN: wasm-ld --export-dynamic-symbol=exported %t.o -o %t.wasm
; RUN: obj2yaml %t.wasm | FileCheck %s

; Test that LTO keeps the symbols in the dynamic list.

target datalayout = "e-m:e-p:32:32-p10:8:8-p20:8:8-i64:64-n32:64-S128-ni:1:10:20"
target triple = "wasm32-unknown-unknown"

define void @exported() {
  ret void
}

define void @other() {
  ret void
}

define void @_start() {
  ret void
}

; CHECK:      - Type:            EXPORT
; CHECK-NEXT:   Exports:
; CHECK-NEXT:     - Name:            memory
; CHECK-NEXT:       Kind:            MEMORY
; CHECK-NEXT:       Index:           0
; CHECK-NEXT:     - Name:            exported
; CHECK-NEXT:       Kind:            FUNCTION
; CHECK-NEXT:       Index:           0
; CHECK-NEXT:     - Name:            _start
; CHECK-NEXT:       Kind:            FUNCTION
; CHECK-NEXT:       Index:           1
; CHECK-NEXT: - Type:            CODE
