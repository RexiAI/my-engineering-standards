#!/usr/bin/env bats
# ac-051-harden-code-principles-gate.bats — acceptance and unit tests for spec 049,
# "Harden scripts/check-code-principles.sh Gate".
#
# Covers AC-051-01 through AC-051-24 from
# specs/051-harden-code-principles-gate/20-acceptance/.

load test_helper
bats_require_minimum_version 1.5.0

CHECKER="$REPO_ROOT/scripts/check-code-principles.sh"

setup() {
  setup_tmpdir
}

teardown() {
  teardown_tmpdir
}

# Helper: generate a file with N lines of harmless statements.
write_java_lines() {
  local path="$1" total="$2"
  {
    echo "public class SizedJava {"
    echo "  public void run() {"
    local i
    for ((i = 3; i <= total - 2; i++)); do
      echo "    int v${i} = ${i};"
    done
    echo "  }"
    echo "}"
  } > "$path"
}

write_ts_lines() {
  local path="$1" total="$2"
  {
    echo "export function run(): number {"
    local i
    for ((i = 2; i <= total - 2; i++)); do
      echo "  const v${i} = ${i};"
    done
    echo "  return 1;"
    echo "}"
  } > "$path"
}

write_py_lines() {
  local path="$1" total="$2"
  {
    echo "def run():"
    local i
    for ((i = 2; i <= total - 1; i++)); do
      echo "    v_${i} = ${i}"
    done
    echo "    return 1"
  } > "$path"
}

write_css_lines() {
  local path="$1" total="$2"
  {
    local i
    for ((i = 1; i <= total; i++)); do
      echo ".c${i} { color: #000; }"
    done
  } > "$path"
}

# ── Task 1: SRP god-file & multi-language max file size ──────────────────────

@test "AC-051-01: Java and JS/TS files over 150 lines fail the gate" {
  mkdir -p "$TMPDIR_HELPER/ac01/src"
  write_java_lines "$TMPDIR_HELPER/ac01/src/Big.java" 151
  write_ts_lines "$TMPDIR_HELPER/ac01/src/big.ts" 151

  run --separate-stderr bash "$CHECKER" --gates solid "$TMPDIR_HELPER/ac01"
  [ "$status" -eq 1 ]
  [[ "$output" == *"FAIL"* ]]
  [[ "$output" == *"Big.java"* ]]
  [[ "$output" == *"big.ts"* ]]
}

@test "AC-051-02: God file with more than 15 methods fails the gate without STRICT_GOD_FILE" {
  mkdir -p "$TMPDIR_HELPER/ac02/src"
  {
    echo "public class GodFile {"
    local i
    for i in $(seq 1 16); do
      echo "  public void m${i}() { System.out.println(${i}); }"
    done
    echo "}"
  } > "$TMPDIR_HELPER/ac02/src/GodFile.java"

  run --separate-stderr env -u STRICT_GOD_FILE bash "$CHECKER" --gates solid "$TMPDIR_HELPER/ac02"
  [ "$status" -eq 1 ]
  [[ "$output" == *"FAIL"* ]]
  [[ "$output" == *"SRP:"* ]]
  [[ "$output" == *"GodFile.java"* ]]
}

@test "AC-051-03: Python file over 150 lines fails the max file-size check" {
  mkdir -p "$TMPDIR_HELPER/ac03/src"
  write_py_lines "$TMPDIR_HELPER/ac03/src/big.py" 151

  run --separate-stderr bash "$CHECKER" --gates solid "$TMPDIR_HELPER/ac03"
  [ "$status" -eq 1 ]
  [[ "$output" == *"FAIL"* ]]
  [[ "$output" == *"big.py"* ]]
}

@test "AC-051-04: CSS file over 200 lines fails the max file-size check" {
  mkdir -p "$TMPDIR_HELPER/ac04"
  write_css_lines "$TMPDIR_HELPER/ac04/styles.css" 201

  run --separate-stderr bash "$CHECKER" --gates solid "$TMPDIR_HELPER/ac04"
  [ "$status" -eq 1 ]
  [[ "$output" != *"No source files found"* ]]
  [[ "$output" == *"FAIL"* ]]
  [[ "$output" == *"styles.css"* ]]
}

@test "AC-051-05: Boundary sizes pass without SRP findings" {
  mkdir -p "$TMPDIR_HELPER/ac05/src"
  {
    echo "public class BoundaryJava {"
    local i
    for i in $(seq 1 15); do
      echo "  public void m${i}() { System.out.println(${i}); }"
    done
    for i in $(seq 17 149); do
      echo "  // pad line ${i}"
    done
    echo "}"
  } > "$TMPDIR_HELPER/ac05/src/BoundaryJava.java"
  write_ts_lines "$TMPDIR_HELPER/ac05/src/boundary.ts" 150
  write_py_lines "$TMPDIR_HELPER/ac05/src/boundary.py" 150
  write_css_lines "$TMPDIR_HELPER/ac05/src/boundary.css" 200

  run --separate-stderr bash "$CHECKER" --gates solid "$TMPDIR_HELPER/ac05"
  [ "$status" -eq 0 ]
  [[ "$output" != *"SRP: god file"* ]]
  [[ "$output" != *"SRP: possible god file"* ]]
  [[ "$output" != *"exceeds max file size"* ]]
}

@test "AC-051-06: Unrelated SOLID checks (OCP, ISP, DIP) remain WARN" {
  mkdir -p "$TMPDIR_HELPER/ac06/src/domain"
  cat > "$TMPDIR_HELPER/ac06/src/Dispatcher.java" <<'JAVA'
public class Dispatcher {
  public void dispatch(int x) {
    switch (x) {
      case 1: System.out.println(1); break;
      case 2: System.out.println(2); break;
      case 3: System.out.println(3); break;
      case 4: System.out.println(4); break;
      default: System.out.println(0);
    }
  }
}
JAVA
  cat > "$TMPDIR_HELPER/ac06/src/Worker.java" <<'JAVA'
public interface Worker {
  void a();
  void b();
  void c();
  void d();
  void e();
  void f();
  void g();
}
JAVA
  cat > "$TMPDIR_HELPER/ac06/src/domain/OrderService.java" <<'JAVA'
package com.example.domain;
import com.example.repository.OrderRepository;
public class OrderService {
  public void run() { System.out.println(1); }
}
JAVA

  run --separate-stderr bash "$CHECKER" --gates solid "$TMPDIR_HELPER/ac06"
  [ "$status" -eq 0 ]
  [[ "$output" == *"WARN"*"OCP:"* ]]
  [[ "$output" == *"WARN"*"ISP:"* ]]
  [[ "$output" == *"WARN"*"DIP:"* ]]
  [[ "$output" != *"FAIL"*"OCP:"* ]]
  [[ "$output" != *"FAIL"*"ISP:"* ]]
  [[ "$output" != *"FAIL"*"DIP:"* ]]
}

# ── Task 2: LSP excessive instanceof chains ──────────────────────────────────

@test "AC-051-07: Java file with three or more instanceof checks fails" {
  mkdir -p "$TMPDIR_HELPER/ac07/src"
  cat > "$TMPDIR_HELPER/ac07/src/Router.java" <<'JAVA'
public class Router {
  public void route(Object o) {
    if (o instanceof A) { System.out.println(1); }
    if (o instanceof B) { System.out.println(2); }
    if (o instanceof C) { System.out.println(3); }
  }
}
JAVA

  run --separate-stderr bash "$CHECKER" --gates solid "$TMPDIR_HELPER/ac07"
  [ "$status" -eq 1 ]
  [[ "$output" == *"FAIL"*"LSP:"* ]]
}

@test "AC-051-08: Java file with two instanceof checks passes" {
  mkdir -p "$TMPDIR_HELPER/ac08/src"
  cat > "$TMPDIR_HELPER/ac08/src/RouterOk.java" <<'JAVA'
public class RouterOk {
  public void route(Object o) {
    if (o instanceof A) { System.out.println(1); }
    if (o instanceof B) { System.out.println(2); }
  }
}
JAVA

  run --separate-stderr bash "$CHECKER" --gates solid "$TMPDIR_HELPER/ac08"
  [ "$status" -eq 0 ]
  [[ "$output" != *"LSP:"* ]]
}

@test "AC-051-09: Python isinstance chains stay WARN" {
  mkdir -p "$TMPDIR_HELPER/ac09/src"
  cat > "$TMPDIR_HELPER/ac09/src/router.py" <<'PY'
def route(obj):
    if isinstance(obj, A):
        return 1
    if isinstance(obj, B):
        return 2
    if isinstance(obj, C):
        return 3
    return 0
PY

  run --separate-stderr bash "$CHECKER" --gates solid "$TMPDIR_HELPER/ac09"
  [ "$status" -eq 0 ]
  [[ "$output" == *"WARN"*"LSP:"* ]]
  [[ "$output" != *"FAIL"*"LSP:"* ]]
}

# ── Task 3: KISS method length and parameter count ───────────────────────────

@test "AC-051-10: Method body over 20 lines fails" {
  mkdir -p "$TMPDIR_HELPER/ac10/src"
  cat > "$TMPDIR_HELPER/ac10/src/LongBody.java" <<'JAVA'
public class LongBody {
  public void longBody() {
    int a = 1;
    int b = 2;
    int c = 3;
    int d = 4;
    int e = 5;
    int f = 6;
    int g = 7;
    int h = 8;
    int i = 9;
    int j = 10;
    int k = 11;
    int l = 12;
    int m = 13;
    int n = 14;
    int o = 15;
    int p = 16;
    int q = 17;
    int r = 18;
    int s = 19;
    int t = 20;
    System.out.println(t);
  }
}
JAVA

  run --separate-stderr bash "$CHECKER" --gates complexity "$TMPDIR_HELPER/ac10"
  [ "$status" -eq 1 ]
  [[ "$output" == *"FAIL"*"Method body >20 lines"* ]]
}

@test "AC-051-11: Method with more than 6 parameters fails" {
  mkdir -p "$TMPDIR_HELPER/ac11/src"
  cat > "$TMPDIR_HELPER/ac11/src/WideParams.java" <<'JAVA'
public class WideParams {
  public void wide(int a, int b, int c, int d, int e, int f, int g) {
    System.out.println(a + b + c + d + e + f + g);
  }
}
JAVA

  run --separate-stderr bash "$CHECKER" --gates complexity "$TMPDIR_HELPER/ac11"
  [ "$status" -eq 1 ]
  [[ "$output" == *"FAIL"*"Method with >6 parameters"* ]]
}

@test "AC-051-12: Boundary method length and parameter count pass" {
  mkdir -p "$TMPDIR_HELPER/ac12/src"
  cat > "$TMPDIR_HELPER/ac12/src/OkMethod.java" <<'JAVA'
public class OkMethod {
  public void ok(int a, int b, int c, int d, int e, int f) {
    int v1 = a + 1;
    int v2 = b + 2;
    int v3 = c + 3;
    int v4 = d + 4;
    int v5 = e + 5;
    int v6 = f + 6;
    int v7 = v1 + v2;
    int v8 = v3 + v4;
    int v9 = v5 + v6;
    int v10 = v7 + v8;
    int v11 = v9 + v10;
    int v12 = v11 + 1;
    int v13 = v12 + 1;
    int v14 = v13 + 1;
    System.out.println(v14);
  }
}
JAVA

  run --separate-stderr bash "$CHECKER" --gates complexity "$TMPDIR_HELPER/ac12"
  [ "$status" -eq 0 ]
  [[ "$output" != *"Method body >20 lines"* ]]
  [[ "$output" != *"Method with >6 parameters"* ]]
}

@test "AC-051-13: Python KISS findings stay WARN during ADR 0006 warn phase" {
  mkdir -p "$TMPDIR_HELPER/ac13/src"
  cat > "$TMPDIR_HELPER/ac13/src/long_fn.py" <<'PY'
def long_fn():
    a = 1
    b = 2
    c = 3
    d = 4
    e = 5
    f = 6
    g = 7
    h = 8
    i = 9
    j = 10
    k = 11
    l = 12
    m = 13
    n = 14
    o = 15
    p = 16
    q = 17
    r = 18
    s = 19
    t = 20
    return t
PY

  run --separate-stderr bash "$CHECKER" --gates complexity "$TMPDIR_HELPER/ac13"
  [ "$status" -eq 0 ]
  [[ "$output" == *"WARN"*"Method body >20 lines (python)"* ]]
  [[ "$output" != *"FAIL"*"Method body >20 lines (python)"* ]]
}

# ── Task 4: Naming >3 parameters ─────────────────────────────────────────────

@test "AC-051-14: Function or method with more than three parameters fails" {
  mkdir -p "$TMPDIR_HELPER/ac14/src"
  cat > "$TMPDIR_HELPER/ac14/src/FourParams.java" <<'JAVA'
public class FourParams {
  public void process(int alpha, int beta, int gamma, int delta) {
    System.out.println(alpha + beta + gamma + delta);
  }
}
JAVA

  run --separate-stderr bash "$CHECKER" --gates naming "$TMPDIR_HELPER/ac14"
  [ "$status" -eq 1 ]
  [[ "$output" == *"FAIL"*"Naming: more than three parameters"* ]]
}

@test "AC-051-15: Function or method with three parameters passes" {
  mkdir -p "$TMPDIR_HELPER/ac15/src"
  cat > "$TMPDIR_HELPER/ac15/src/ThreeParams.java" <<'JAVA'
public class ThreeParams {
  public void process(int alpha, int beta, int gamma) {
    System.out.println(alpha + beta + gamma);
  }
}
JAVA

  run --separate-stderr bash "$CHECKER" --gates naming "$TMPDIR_HELPER/ac15"
  [ "$status" -eq 0 ]
  [[ "$output" != *"Naming: more than three parameters"* ]]
}

@test "AC-051-16: Other naming heuristics remain WARN and shell files remain excluded" {
  mkdir -p "$TMPDIR_HELPER/ac16/src"
  cat > "$TMPDIR_HELPER/ac16/src/Counters.java" <<'JAVA'
public class Counters {
  public void run() {
    int x = 1;
    System.out.println(x);
  }
}
JAVA
  cat > "$TMPDIR_HELPER/ac16/src/vars.sh" <<'SH'
#!/bin/bash
x=1
SH

  run --separate-stderr env STRICT_CLEAN_CODE=1 bash "$CHECKER" --gates naming --blocking naming "$TMPDIR_HELPER/ac16"
  [ "$status" -eq 0 ]
  [[ "$output" == *"WARN"*"Naming: single-character identifier"* ]]
  [[ "$output" != *"FAIL"*"Naming:"* ]]
  [[ "$output" != *"vars.sh"* ]]
}

# ── Task 5: Java record exemption & YAGNI single-impl WARN ───────────────────

@test "AC-051-17: Java record declarations with empty bodies do not trigger empty-method-body" {
  mkdir -p "$TMPDIR_HELPER/ac17/src"
  cat > "$TMPDIR_HELPER/ac17/src/InvoiceDto.java" <<'JAVA'
public record InvoiceDto(String id, int amount) {}
record Tag(String name) { }
JAVA

  run --separate-stderr bash "$CHECKER" --gates yagni "$TMPDIR_HELPER/ac17"
  [ "$status" -eq 0 ]
  [[ "$output" != *"Empty method body (java)"* ]]
}

@test "AC-051-18: Genuine Java empty method body still warns" {
  mkdir -p "$TMPDIR_HELPER/ac18/src"
  cat > "$TMPDIR_HELPER/ac18/src/EmptyBody.java" <<'JAVA'
public class EmptyBody {
  public void nothing() { }
}
JAVA

  run --separate-stderr bash "$CHECKER" --gates yagni "$TMPDIR_HELPER/ac18"
  [ "$status" -eq 0 ]
  [[ "$output" == *"WARN"*"Empty method body (java)"* ]]
}

@test "AC-051-19: Single-implementation hexagonal port interface stays WARN" {
  mkdir -p "$TMPDIR_HELPER/ac19/src"
  cat > "$TMPDIR_HELPER/ac19/src/ErpPort.java" <<'JAVA'
public interface ErpPort { void sync(); }
JAVA
  cat > "$TMPDIR_HELPER/ac19/src/SapErpAdapter.java" <<'JAVA'
public class SapErpAdapter implements ErpPort {
  public void sync() { System.out.println("ok"); }
}
JAVA

  run --separate-stderr bash "$CHECKER" --gates yagni "$TMPDIR_HELPER/ac19"
  [ "$status" -eq 0 ]
  [[ "$output" == *"WARN"*"YAGNI: interface ErpPort has exactly one implementation"* ]]
  [[ "$output" != *"FAIL"*"YAGNI: interface ErpPort"* ]]
}

# ── Task 6: DRY import-block exemption ───────────────────────────────────────

@test "AC-051-20: Identical consecutive import blocks do not trigger DRY duplication" {
  mkdir -p "$TMPDIR_HELPER/ac20/src"
  cat > "$TMPDIR_HELPER/ac20/src/Alpha.java" <<'JAVA'
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.Optional;
import java.time.Instant;
public class Alpha {
  public int alphaValue() { return 1; }
}
JAVA
  cat > "$TMPDIR_HELPER/ac20/src/Beta.java" <<'JAVA'
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.Optional;
import java.time.Instant;
public class Beta {
  public String betaLabel() { return "beta"; }
}
JAVA

  run --separate-stderr bash "$CHECKER" --gates dry "$TMPDIR_HELPER/ac20"
  [ "$status" -eq 0 ]
  [[ "$output" != *"Possible duplication"* ]]
}

@test "AC-051-21: Genuine four-line code duplicate still warns" {
  mkdir -p "$TMPDIR_HELPER/ac21/src"
  cat > "$TMPDIR_HELPER/ac21/src/DupOne.java" <<'JAVA'
public class DupOne {
  public void compute() {
    int alpha = 10;
    int beta = 20;
    int gamma = alpha + beta;
    System.out.println(gamma);
  }
}
JAVA
  cat > "$TMPDIR_HELPER/ac21/src/DupTwo.java" <<'JAVA'
public class DupTwo {
  public void execute() {
    int alpha = 10;
    int beta = 20;
    int gamma = alpha + beta;
    System.out.println(gamma);
  }
}
JAVA

  run --separate-stderr bash "$CHECKER" --gates dry "$TMPDIR_HELPER/ac21"
  [ "$status" -eq 0 ]
  [[ "$output" == *"WARN"*"Possible duplication"* ]]
}

# ── Task 7: Test suite updates and Self CI verification ──────────────────────

@test "AC-051-22: Selftest and blame suites pass with promoted rules and exemptions" {
  run --separate-stderr bash "$REPO_ROOT/scripts/check-code-principles.selftest.sh"
  [ "$status" -eq 0 ]
  [[ "$output" == *"check-code-principles selftest:"* ]]

  run --separate-stderr bash "$REPO_ROOT/scripts/tests/check-code-principles-blame.sh"
  [ "$status" -eq 0 ]
  [[ "$output" == *"check-code-principles-blame: all cases pass."* ]]
}

@test "AC-051-23: Gate consistency, bats-assertions, and scenario traceability pass" {
  run --separate-stderr bash "$REPO_ROOT/scripts/check-gate-consistency.sh"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Gate consistency check: PASSED"* ]]

  run --separate-stderr bash "$REPO_ROOT/scripts/check-bats-assertions.sh"
  [ "$status" -eq 0 ]
  [[ "$output" == *"PASS"*"check-bats-assertions"* ]]

  if [ -d "$REPO_ROOT/specs/051-harden-code-principles-gate" ]; then
    run --separate-stderr bash "$REPO_ROOT/scripts/check-scenario-traceability.sh" --spec 051-harden-code-principles-gate
  else
    run --separate-stderr bash "$REPO_ROOT/scripts/check-scenario-traceability.sh"
  fi
  [ "$status" -eq 0 ]
  [[ "$output" == *"Scenario traceability check:"* ]]
}

@test "AC-051-24: Shell syntax check and repository validation pass" {
  run --separate-stderr bash -c 'for f in "$1"/scripts/*.sh; do bash -n "$f" || exit 1; done' _ "$REPO_ROOT"
  [ "$status" -eq 0 ]

  run --separate-stderr make -C "$REPO_ROOT" validate-all
  [ "$status" -eq 0 ]
  [[ "$output" == *"All validations passed."* ]]
}
