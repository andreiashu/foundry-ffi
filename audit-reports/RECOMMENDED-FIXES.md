# Recommended Fixes: foundry-ffi

**Generated**: 2026-12-21
**Covers**: All Medium and Low findings from FINAL-SECURITY-REPORT.md

---

## [M-1] Fix Test Suite — Add Non-FFI Tests

**Finding**: Tests fail because `vm.ffi` is disabled. Zero effective coverage.

**Before** (`test/SimpleMath.t.sol`):
```solidity
// Only test — requires FFI which is disabled
function testIncrement(uint256 _a) public {
    vm.assume(_a < type(uint256).max);
    assertEq(simpleMath.increment(_a), scriptIncrement(_a));
    // ^^^ scriptIncrement() calls vm.ffi() — fails when ffi = false
}
```

**After** — add standalone tests that don't require FFI:
```solidity
// New: standalone fuzz test — no FFI needed
function testIncrement_Standalone(uint256 _a) public view {
    vm.assume(_a < type(uint256).max);
    assertEq(simpleMath.increment(_a), _a + 1);
}

// New: boundary test — max value should revert
function testIncrement_MaxReverts() public {
    vm.expectRevert("cannot increment max uint256");
    simpleMath.increment(type(uint256).max);
}

// New: specific known values
function testIncrement_KnownValues() public view {
    assertEq(simpleMath.increment(0), 1);
    assertEq(simpleMath.increment(1), 2);
    assertEq(simpleMath.increment(100), 101);
    assertEq(simpleMath.increment(type(uint256).max - 1), type(uint256).max);
}

// Keep existing FFI differential test — runs only when --ffi is passed
function testIncrement(uint256 _a) public {
    vm.assume(_a < type(uint256).max);
    assertEq(simpleMath.increment(_a), scriptIncrement(_a));
}
```

---

## [L-1] Pin Compiler Version

**Finding**: `^0.8.13` encompasses 9 compiler versions with known bugs.

**Before** (`src/SimpleMath.sol:L2`):
```solidity
pragma solidity ^0.8.13;
```

**After**:
```solidity
pragma solidity 0.8.26;
```

Also update `foundry.toml` to match:
```toml
[profile.default]
src = "src"
out = "out"
libs = ["lib"]
ffi = false
fs_permissions = []
solc = "0.8.26"

[fuzz]
runs = 256
```

**Why 0.8.26**: This is a stable, bug-fixed version that avoids all nine known bugs in the `^0.8.13` range. Use `0.8.20` or later for PUSH0 support (mainnet/Shanghai). Use `0.8.19` if targeting pre-Shanghai L2s to avoid PUSH0.

---

## [L-2] Set Explicit EVM Version for L2 Compatibility

**Finding**: Floating EVM target may emit PUSH0 opcodes unsupported on some L2s.

**Before** (`foundry.toml`):
```toml
[profile.default]
src = "src"
out = "out"
libs = ["lib"]
ffi = false
```

**After** (choose based on deployment target):

For Ethereum mainnet or Shanghai-compatible L2s:
```toml
[profile.default]
src = "src"
out = "out"
libs = ["lib"]
ffi = false
evm_version = "shanghai"
```

For pre-Shanghai L2s (Arbitrum pre-upgrade, etc.):
```toml
[profile.default]
src = "src"
out = "out"
libs = ["lib"]
ffi = false
evm_version = "paris"
```

---

## [L-3] Change Function Visibility from `public` to `external`

**Finding**: `increment` is never called internally; `external` is more gas-efficient.

**Before** (`src/SimpleMath.sol:L6`):
```solidity
function increment(uint256 _number) public pure returns (uint256) {
```

**After**:
```solidity
function increment(uint256 _number) external pure returns (uint256) {
```

**Gas impact**: Saves ~24 gas per call for `uint256` parameters (calldata vs memory copy).

---

## [L-4] Add NatSpec Documentation

**Finding**: No `@notice`, `@param`, or `@return` tags.

**Before** (`src/SimpleMath.sol`):
```solidity
// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

contract SimpleMath {

    function increment(uint256 _number) public pure returns (uint256) {
      require(_number < type(uint256).max, "cannot increment max uint256");
      return _number+ 1;
    }
}
```

**After** (complete patched file):
```solidity
// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

/// @title SimpleMath
/// @notice Provides simple pure arithmetic operations with overflow protection
contract SimpleMath {

    /// @notice Increments a uint256 by 1
    /// @dev Reverts if the input equals type(uint256).max to prevent overflow
    /// @param _number The value to increment; must be less than type(uint256).max
    /// @return The result of _number + 1
    function increment(uint256 _number) external pure returns (uint256) {
        require(_number < type(uint256).max, "cannot increment max uint256");
        return _number + 1;
    }
}
```

This patch also:
- Fixes the formatting issue (`_number+ 1` → `_number + 1`) [I-2]
- Changes license from `UNLICENSED` to `MIT` [I-3] (adjust as appropriate)
- Changes `public` to `external` [L-3]
- Pins pragma to `0.8.26` [L-1]

---

## Summary of All Changes

| File | Change | Addresses |
|------|--------|-----------|
| `src/SimpleMath.sol` | Pin pragma to `0.8.26` | L-1 |
| `src/SimpleMath.sol` | Add explicit EVM version in foundry.toml | L-2 |
| `src/SimpleMath.sol` | Change `public` → `external` | L-3 |
| `src/SimpleMath.sol` | Add NatSpec | L-4 |
| `src/SimpleMath.sol` | Fix formatting (`_number+ 1`) | I-2 |
| `test/SimpleMath.t.sol` | Add non-FFI standalone tests | M-1 |
| `foundry.toml` | Pin `solc = "0.8.26"` and set `evm_version` | L-1, L-2 |
