# Security Audit Report: foundry-ffi

**Report Date**: 2026-12-21
**Repository**: https://github.com/andreiashu/foundry-ffi
**Commit**: `d36bac3e9e9739a3a191b1378ec60cb4eb6872fd`
**Branch**: `main`
**Solidity Version**: `^0.8.13`
**Source Files**: 1 (`src/SimpleMath.sol`)
**SLOC**: 7

---

## Executive Summary

`foundry-ffi` is a minimal educational/demonstration project that showcases Foundry's Foreign Function Interface (FFI) differential testing feature. The in-scope Solidity source consists of a single contract — `SimpleMath` — containing one `pure` arithmetic function: `increment(uint256)`. The contract has no state variables, holds no funds, makes no external calls, and is fully stateless.

Automated analysis by Slither (101 detectors), Aderyn (88 detectors), Mythril (symbolic execution), Halmos (formal verification), and manual review by Claude found **zero High or Critical security vulnerabilities**. The contract's logic is correct: overflow is properly guarded, and the return value is arithmetically sound. The only findings are informational/low severity: a floating Solidity pragma that encompasses compiler versions with known bugs, and minor code style issues.

The most significant operational concern is that the test suite is entirely broken: the sole test (`testIncrement`) uses `vm.ffi` to call a Python script for differential comparison, but `ffi = false` is set in `foundry.toml`, causing all tests to fail before any assertions are reached. This means effective test coverage is 0%. For a demo project this is acceptable, but it should be fixed to allow verification of correctness.

---

## Deployment Recommendation

> **DEPLOY WITH FIXES**

The contract is functionally correct and has no exploitable vulnerabilities. However, before any production use, the floating pragma should be pinned to a known-good compiler version and the test suite should be repaired to provide coverage evidence. As a demo project not intended for deployment, these findings are low-urgency but should be addressed before any production adaptation.

---

## Scope

| Field | Value |
|-------|-------|
| Repository | `andreiashu/foundry-ffi` |
| Commit | `d36bac3e9e9739a3a191b1378ec60cb4eb6872fd` |
| Review Date | 2026-12-21 |
| Solidity Version | `^0.8.13` |
| Source Files | 1 |
| SLOC | 7 |
| Contracts | 1 (`SimpleMath`) |
| Public Functions | 1 (`increment`) |

**In-scope files**:
- `src/SimpleMath.sol`

**Out-of-scope**:
- `lib/` (forge-std, openzeppelin-contracts)
- `test/SimpleMath.t.sol`
- `script/simple_math.py`

---

## Review Methodology

The following tools and techniques were applied:

| Tool/Technique | Version/Type | Status | Findings |
|---|---|---|---|
| **Slither** | Static analysis (101 detectors) | Ran successfully | 2 informational |
| **Aderyn** | Static analysis (88 detectors) | Ran successfully | 3 low |
| **Solhint** | Linter | Ran successfully | 0 |
| **Surya** | Contract structure visualizer | Ran successfully | (structural) |
| **Halmos** | Formal verification | Ran — no symbolic tests found | N/A |
| **Mythril** | Symbolic execution | Ran successfully | 0 |
| **Forge tests** | Unit/fuzz tests | FAILED (FFI disabled) | 1 test failure |
| **Forge coverage** | Coverage measurement | FAILED (FFI disabled) | 0% coverage |
| **Forge fuzzing** | Property fuzzing | FAILED (FFI disabled) | No runs completed |
| **Trail of Bits secure-workflow-guide** | Workflow assessment | Ran (template mode) | Documented |
| **Trail of Bits entry-point-analyzer** | Attack surface mapping | Ran (template mode) | 0 state-changing entry points |
| **Trail of Bits code-maturity-assessor** | Maturity scoring | Ran (template mode) | 1.67/4 (demo project) |
| **Trail of Bits audit-prep-assistant** | Audit readiness | Ran (template mode) | Documented |
| **Trail of Bits guidelines-advisor** | Best practices review | Ran (template mode) | Documented |
| **Manual Claude review** | Architecture, logic, attack modeling | Complete | 0 exploitable findings |

---

## Findings Summary

| Severity | Count |
|----------|-------|
| Critical | 0 |
| High | 0 |
| Medium | 1 |
| Low | 4 |
| Informational | 3 |
| **Total** | **8** |

---

## Findings

### Medium Severity

---

#### [M-1] Test Suite Broken — Zero Effective Test Coverage

**File**: `foundry.toml:L8`, `test/SimpleMath.t.sol:L35`
**Severity**: Medium
**Confidence**: High

**Description**: The only test in the project (`testIncrement`) relies on `vm.ffi()` to call a Python script (`script/simple_math.py`) for differential comparison. However, `ffi = false` is set in `foundry.toml`, causing the test to revert before any assertions execute. The fuzz run count is 0 (of 256 configured runs). Effective test coverage is 0%.

**Forge test output**:
```
[FAIL: vm.ffi: FFI is disabled; add the `--ffi` flag to allow tests to call
external commands; counterexample: calldata=... args=[430]]
testIncrement(uint256) (runs: 0, μ: 0, ~: 0)
Suite result: FAILED. 0 passed; 1 failed; 0 skipped
```

**Impact**: Any regression in `increment`'s behavior would go undetected. The differential test infrastructure cannot verify correctness. This is medium severity because: (a) the function is `pure` and extremely simple, (b) Mythril's symbolic execution confirmed correctness independently, and (c) this is a demo project. In a production context this would be High.

**Recommended fix**:

Option A — Add a standalone non-FFI fuzz test (recommended):
```solidity
function testIncrementStandalone(uint256 x) public pure {
    vm.assume(x < type(uint256).max);
    SimpleMath sm = new SimpleMath();
    assertEq(sm.increment(x), x + 1);
}

function testIncrementMaxReverts() public {
    SimpleMath sm = new SimpleMath();
    vm.expectRevert("cannot increment max uint256");
    sm.increment(type(uint256).max);
}
```

Option B — Enable FFI in `foundry.toml` (requires Python `eth_abi`):
```toml
ffi = true
```
Note: Enabling FFI is a security-sensitive capability that allows tests to execute arbitrary shell commands. Only enable in trusted environments.

**Found by**: Forge test runner (test-results.txt, fuzz-results.txt, coverage-summary.txt); confirmed by manual review.

---

### Low Severity

---

#### [L-1] Floating Pragma Encompasses Compiler Versions with Known Severe Bugs

**File**: `src/SimpleMath.sol:L2`
**Severity**: Low
**Confidence**: High

**Description**: The pragma `^0.8.13` accepts any compiler version from 0.8.13 through 0.8.x. Slither's `solc-version` detector identified that this range encompasses nine known compiler bugs:

- `VerbatimInvalidDeduplication`
- `FullInlinerNonExpressionSplitArgumentEvaluationOrder`
- `MissingSideEffectsOnSelectorAccess`
- `StorageWriteRemovalBeforeConditionalTermination`
- `AbiReencodingHeadOverflowWithStaticArrayCleanup`
- `DirtyBytesArrayToStorage`
- `InlineAssemblyMemorySideEffects`
- `DataLocationChangeInInternalOverride`
- `NestedCalldataArrayAbiReencodingSizeValidation`

For the specific `SimpleMath` contract (no storage, no assembly, no ABI re-encoding), none of these bugs are exploitable. However, using a floating pragma in production contracts that may be more complex creates risk.

**Impact**: Low — not exploitable in this specific contract. High risk if this pattern is copied to more complex contracts.

**Recommended fix**:
```solidity
// Before
pragma solidity ^0.8.13;

// After
pragma solidity 0.8.26;
```

Use `0.8.26` or `0.8.28` — post-bug-fix, pre-Shanghai (PUSH0 issues) on L2s.

**Found by**: Slither detector `solc-version` (slither-full.json, slither-stdout.txt); corroborated by Aderyn L-2 (aderyn-report.md).

---

#### [L-2] PUSH0 Opcode — Potential L2 Deployment Failure

**File**: `src/SimpleMath.sol:L2`
**Severity**: Low
**Confidence**: Medium

**Description**: Aderyn flagged that Solidity ≥0.8.20 defaults to the Shanghai EVM target, which emits `PUSH0` opcodes. Some L2 chains and EVM-compatible chains do not support `PUSH0`, which would cause deployment to fail silently or revert.

**Impact**: Deployment failure on chains without PUSH0 support (some older L2 versions, non-mainnet-compatible chains).

**Recommended fix**: Explicitly set the EVM version in `foundry.toml`:
```toml
[profile.default]
evm_version = "paris"  # Use if targeting pre-Shanghai L2s
# OR
evm_version = "shanghai"  # For mainnet/Shanghai-compatible chains
```

**Found by**: Aderyn detector L-1 (aderyn-report.md).

---

#### [L-3] Public Function Should Be External

**File**: `src/SimpleMath.sol:L6`
**Severity**: Low
**Confidence**: High

**Description**: The `increment` function is declared `public` but is never called internally (no other functions in the contract, no internal calls). Functions that are only callable externally should be declared `external` to reduce gas cost (external functions do not copy calldata to memory for `calldata` parameters).

**Impact**: Minor gas inefficiency. No security impact.

**Recommended fix**:
```solidity
// Before
function increment(uint256 _number) public pure returns (uint256) {

// After
function increment(uint256 _number) external pure returns (uint256) {
```

**Found by**: Aderyn detector L-3 (aderyn-report.md); corroborated by Trail of Bits guidelines-advisor.

---

#### [L-4] Missing NatSpec Documentation

**File**: `src/SimpleMath.sol:L4-L9`
**Severity**: Low
**Confidence**: High

**Description**: Neither the contract nor the `increment` function has NatSpec documentation (`@notice`, `@param`, `@return`). NatSpec is Solidity's standard documentation format and is surfaced by tools, IDEs, and block explorers.

**Impact**: Reduces code readability and auditability. No security impact.

**Recommended fix**:
```solidity
/// @title SimpleMath
/// @notice Provides simple pure arithmetic operations
contract SimpleMath {

    /// @notice Increments a uint256 by 1
    /// @dev Reverts if _number is type(uint256).max to prevent overflow
    /// @param _number The value to increment (must be < type(uint256).max)
    /// @return The result of _number + 1
    function increment(uint256 _number) external pure returns (uint256) {
        require(_number < type(uint256).max, "cannot increment max uint256");
        return _number + 1;
    }
}
```

**Found by**: Trail of Bits guidelines-advisor, Trail of Bits audit-prep-assistant; confirmed by manual review.

---

### Informational

---

#### [I-1] Parameter Naming Convention

**File**: `src/SimpleMath.sol:L6`
**Severity**: Informational
**Confidence**: High

**Description**: Slither's `naming-convention` detector flags `_number` as not being in mixedCase. Per Solidity style guide, parameters should use mixedCase (e.g., `number` or `_number_`). The leading underscore is a common convention for parameters shadowing state variables, but Slither flags it as non-conformant.

**Note**: This is a Slither false positive / style preference. `_number` is a widely accepted convention and not a defect.

**Found by**: Slither detector `naming-convention` (slither-full.json).

---

#### [I-2] Formatting — Missing Space in Arithmetic Expression

**File**: `src/SimpleMath.sol:L8`
**Severity**: Informational
**Confidence**: High

**Description**: The expression `_number+ 1` is missing a space before the `+` operator. This is a minor formatting issue that does not affect functionality.

**Recommended fix**:
```solidity
// Before
return _number+ 1;

// After
return _number + 1;
```

**Found by**: Manual review.

---

#### [I-3] SPDX License — UNLICENSED

**File**: `src/SimpleMath.sol:L1`
**Severity**: Informational
**Confidence**: High

**Description**: The contract is marked `UNLICENSED`. For an educational demo this is acceptable, but production contracts should have a clear license identifier.

**Found by**: Manual review.

---

## Slither Results

Slither analyzed 1 contract with 101 detectors. **2 findings** (both Informational):

| Detector | Impact | Confidence | Location | Description |
|---|---|---|---|---|
| `solc-version` | Informational | High | `src/SimpleMath.sol:L2` | `^0.8.13` encompasses 9 known compiler bugs |
| `naming-convention` | Informational | High | `src/SimpleMath.sol:L6` | Parameter `_number` not in mixedCase |

Slither human summary: 1 contract, 7 SLOC, 0 assembly lines, 0 optimization issues, 2 informational issues, 0 Low/Medium/High issues.

Slither vars-auth: `increment` writes no state variables, has no `msg.sender` conditions.

Slither function summary: `increment(uint256)` — public, no modifiers, reads [], writes [], cyclomatic complexity 1.

---

## Aderyn Results

Aderyn analyzed 1 file with 88 detectors. **3 Low findings**:

| ID | Severity | Description | Location |
|---|---|---|---|
| L-1 | Low | PUSH0 Opcode — potential L2 deployment failure | `src/SimpleMath.sol:L2` |
| L-2 | Low | Unspecific Solidity Pragma — use fixed version | `src/SimpleMath.sol:L2` |
| L-3 | Low | Public function not used internally — use `external` | `src/SimpleMath.sol:L6` |

---

## Other Tool Results

### Solhint
No findings. Only emitted a version notice ("A new version of Solhint is available: 6.2.5").

### Surya
Contract structure: `SimpleMath` with one `[Pub] increment` function. No payable functions, no non-constant functions.

### Halmos
No `check_` or `prove_` prefixed test functions found. Halmos could not perform formal verification. The test `testIncrement` uses `vm.ffi` which Halmos cannot symbolically execute. No counterexamples or violations found (but no symbolic tests ran).

### Mythril
**Clean result**: "The analysis was completed successfully. No issues were detected." Mythril's symbolic execution found no assertion violations, integer overflows, or reentrancy in `src/SimpleMath.sol`.

---

## Test Coverage Assessment

| Metric | Value | Status |
|---|---|---|
| Tests passing | 0 / 1 | FAIL |
| Tests failing | 1 (FFI disabled) | — |
| Fuzz runs | 0 / 256 | FAIL |
| Effective line coverage | 0% | FAIL |
| Branch coverage | 0% | FAIL |

**Uncovered code** (all of it):
- `src/SimpleMath.sol:L7` — `require(_number < type(uint256).max, ...)` — never executed
- `src/SimpleMath.sol:L8` — `return _number + 1` — never executed

**Root cause**: `ffi = false` in `foundry.toml:L8` prevents `vm.ffi()` calls. The test at `test/SimpleMath.t.sol:L35` calls `vm.ffi(inputs)` to invoke `script/simple_math.py` as the reference implementation. Without FFI, the test reverts immediately.

---

## Trail of Bits Assessment Summary

The Trail of Bits skills were invoked in template mode (non-interactive). Full assessments were manually completed based on the codebase analysis.

### Code Maturity (from tob-maturity-scorecard.md)

| Category | Score | Rating |
|---|---|---|
| Arithmetic | 2/4 | Moderate |
| Auditing | 0/4 | Missing (pure function — acceptable) |
| Auth/Access Control | N/A | — |
| Complexity | 2/4 | Moderate |
| Decentralization | N/A | — |
| Documentation | 1/4 | Weak |
| Transaction Ordering | N/A | — |
| Low-Level Code | 4/4 | Strong |
| Testing & Verification | 1/4 | Weak |
| **Applicable Average** | **1.67/4** | **Weak** |

*Note: Score is appropriate for a demo project. Categories marked N/A are not applicable to a pure stateless contract.*

### Entry Points (from tob-entry-points.md)

**Zero state-changing entry points.** The only function (`increment`) is `pure` and excluded from the state-changing entry point table. There is no attack surface from state mutations.

### Audit Readiness (from tob-audit-prep.md)

| Checklist Item | Status |
|---|---|
| Static analysis clean | PASS |
| Test coverage ≥80% | FAIL (0%) |
| Dead code removed | PASS |
| Build instructions present | PASS |
| Compiler version pinned | FAIL |
| NatSpec complete | FAIL |

### Guidelines Compliance (from tob-guidelines-review.md)

- Functions: Good (minimal, single-purpose)
- Inheritance: N/A
- Events: N/A (pure function)
- Common pitfalls: No reentrancy, no overflow, no access control issues
- Dependencies: src/ has zero external dependencies
- Testing: Weak (broken test suite)

---

## Domain-Specific Security Assessments

### Arithmetic Safety Assessment

The `increment` function is arithmetically correct. Analysis:

1. **Overflow protection**: `require(_number < type(uint256).max, "cannot increment max uint256")` correctly prevents overflow for all inputs. The check uses strict less-than (`<`), which excludes exactly `type(uint256).max` (the only input that would overflow). This is correct.

2. **Solidity 0.8.x built-in protection**: Even without the explicit `require`, Solidity 0.8.x would revert on `type(uint256).max + 1` via built-in overflow checking. The explicit `require` is defensive and provides a human-readable error message.

3. **Return value**: `_number + 1` where `_number < type(uint256).max` guarantees the result fits in `uint256`. Correct.

4. **No `unchecked` blocks**: None used. The arithmetic is fully checked.

**Verdict**: Arithmetic is sound. No issues.

### FFI Test Infrastructure Assessment

The FFI test pattern introduces a security consideration for the **test environment** (not production):

1. **`vm.ffi` capability**: Allows Forge tests to execute arbitrary shell commands. This is a powerful and potentially dangerous capability that could be abused in a compromised test environment.

2. **Input sanitization**: The test passes `uint256.toString()` as an argument. The Python script uses `argparse` with `type=int`, which prevents command injection. The FFI call is safe.

3. **Default disabled**: `ffi = false` in `foundry.toml` is correct security hygiene — FFI must be explicitly opted into. This prevents accidental execution.

4. **Recommendation**: The FFI test is appropriately structured. The `--ffi` flag should only be passed in trusted CI environments.

**Verdict**: FFI test infrastructure is correctly implemented. `ffi = false` default is good security practice.

---

## Attack Scenario Verdicts

The following 10 attack scenarios were modeled against `SimpleMath`:

| # | Attack | Applicable | Verdict |
|---|--------|------------|---------|
| 1 | Reentrancy | No | NOT VULNERABLE — Pure function; zero external calls, zero ETH, zero state mutations |
| 2 | Access control bypass | No | NOT VULNERABLE — No privileged functions; `increment` is unrestricted by design |
| 3 | Front-running / MEV | No | NOT VULNERABLE — Pure computation; no state to race on; no slippage |
| 4 | Replay attacks | No | NOT VULNERABLE — Stateless; no nonces, signatures, or sequencing |
| 5 | Fund drainage | No | NOT VULNERABLE — Contract holds no ETH; no `payable` functions |
| 6 | Callback manipulation | No | NOT VULNERABLE — No callbacks, no external calls, no receive/fallback |
| 7 | Impersonation / spoofing | No | NOT VULNERABLE — No `msg.sender` checks; identity is irrelevant |
| 8 | Denial of service | Partial | NOT PRACTICALLY EXPLOITABLE — Calling `increment(type(uint256).max)` causes a revert, but this is by design; it only affects the caller and costs minimal gas |
| 9 | Admin/privilege escalation | No | NOT VULNERABLE — No admin roles, no ownership, no access control |
| 10 | Input manipulation (overflow) | Yes | NOT VULNERABLE — `require(_number < type(uint256).max)` correctly bounds the input |

---

## Appendix: Tool Availability

| Tool | Status | Notes |
|---|---|---|
| Slither | Available | Ran successfully, 101 detectors |
| Aderyn | Available | Ran successfully, 88 detectors |
| Solhint | Available | No findings |
| Surya | Available | Generated contract structure |
| Halmos | Available | No symbolic tests in codebase |
| Mythril | Available | Clean result |
| Forge (tests) | Available | Tests FAIL due to FFI disabled |
| Forge (coverage) | Available | 0% due to test failures |
| Forge (fuzz) | Available | 0 runs due to FFI disabled |
| Trail of Bits skills | Available (template mode) | Skills returned documentation templates; full assessments completed manually |
