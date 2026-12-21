// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

import "forge-std/Test.sol";
import "../src/SimpleMath.sol";

/// @notice Comprehensive test suite for SimpleMath
/// Covers: unit tests, fuzz tests, boundary tests, invariant tests, and Halmos symbolic tests
/// Run: forge test -vvvv
/// Run fuzz only: forge test --match-test "Fuzz" -vvvv
/// Run invariant: forge test --match-test "invariant" -vvvv
/// Run symbolic (Halmos): halmos --match-contract SimpleMathHalmosTest
contract SimpleMathTest is Test {
    SimpleMath public sm;

    function setUp() public {
        sm = new SimpleMath();
    }

    // =========================================================
    // UNIT TESTS — fixed known values
    // =========================================================

    function test_Increment_Zero() public view {
        assertEq(sm.increment(0), 1);
    }

    function test_Increment_One() public view {
        assertEq(sm.increment(1), 2);
    }

    function test_Increment_Hundred() public view {
        assertEq(sm.increment(100), 101);
    }

    function test_Increment_LargeValue() public view {
        uint256 large = 1e18;
        assertEq(sm.increment(large), large + 1);
    }

    function test_Increment_MaxMinusOne() public view {
        uint256 almostMax = type(uint256).max - 1;
        assertEq(sm.increment(almostMax), type(uint256).max);
    }

    // =========================================================
    // BOUNDARY TESTS
    // =========================================================

    /// @notice type(uint256).max must revert — overflow guard
    function test_Increment_MaxReverts() public {
        vm.expectRevert("cannot increment max uint256");
        sm.increment(type(uint256).max);
    }

    /// @notice type(uint256).max - 1 must NOT revert (edge of valid range)
    function test_Increment_MaxMinusOneDoesNotRevert() public view {
        uint256 result = sm.increment(type(uint256).max - 1);
        assertEq(result, type(uint256).max);
    }

    // =========================================================
    // FUZZ TESTS — randomized inputs
    // =========================================================

    /// @notice For all valid inputs, increment returns input + 1
    function testFuzz_Increment_ReturnsInputPlusOne(uint256 x) public view {
        vm.assume(x < type(uint256).max);
        assertEq(sm.increment(x), x + 1);
    }

    /// @notice increment is strictly monotonically increasing
    function testFuzz_Increment_IsMonotonic(uint256 a, uint256 b) public view {
        vm.assume(a < type(uint256).max);
        vm.assume(b < type(uint256).max);
        vm.assume(a < b);
        assertLt(sm.increment(a), sm.increment(b));
    }

    /// @notice increment(x) is always greater than x (for valid inputs)
    function testFuzz_Increment_ResultGreaterThanInput(uint256 x) public view {
        vm.assume(x < type(uint256).max);
        assertGt(sm.increment(x), x);
    }

    /// @notice increment of two different values yields two different results
    function testFuzz_Increment_IsInjective(uint256 a, uint256 b) public view {
        vm.assume(a < type(uint256).max);
        vm.assume(b < type(uint256).max);
        vm.assume(a != b);
        assertNotEq(sm.increment(a), sm.increment(b));
    }

    // =========================================================
    // INVARIANT TESTS — stateless contract invariants
    // Since SimpleMath is pure/stateless, invariant tests focus
    // on function-level mathematical properties.
    // =========================================================

    /// @notice increment is consistent across multiple calls (pure, deterministic)
    function testFuzz_Increment_IsDeterministic(uint256 x) public view {
        vm.assume(x < type(uint256).max);
        uint256 result1 = sm.increment(x);
        uint256 result2 = sm.increment(x);
        assertEq(result1, result2);
    }

    /// @notice increment(x) - x == 1 for all valid x
    function testFuzz_Increment_DeltaIsAlwaysOne(uint256 x) public view {
        vm.assume(x < type(uint256).max);
        assertEq(sm.increment(x) - x, 1);
    }

    // =========================================================
    // REVERT TESTS — explicit revert verification
    // =========================================================

    /// @notice Only type(uint256).max should revert
    function testFuzz_Increment_OnlyMaxReverts(uint256 x) public {
        if (x == type(uint256).max) {
            vm.expectRevert("cannot increment max uint256");
            sm.increment(x);
        } else {
            // Should not revert — consume return value to avoid compiler warning
            uint256 result = sm.increment(x);
            assertEq(result, x + 1);
        }
    }

    // =========================================================
    // GAS TESTS — verify gas usage stays within expected bounds
    // =========================================================

    /// @notice Confirm increment costs less than 10,000 gas
    function test_Increment_GasUsage() public {
        uint256 gasBefore = gasleft();
        sm.increment(42);
        uint256 gasUsed = gasBefore - gasleft();
        assertLt(gasUsed, 10_000, "increment used unexpectedly high gas");
    }
}

// =========================================================
// INVARIANT HANDLER — for forge invariant testing
// forge test --match-contract SimpleMathInvariantTest
// =========================================================

contract SimpleMathInvariantTest is Test {
    SimpleMath public sm;
    uint256 public lastInput;
    uint256 public lastOutput;
    bool public wasCalled;

    function setUp() public {
        sm = new SimpleMath();
    }

    /// @notice Call increment with a random valid input
    function callIncrement(uint256 x) public {
        x = bound(x, 0, type(uint256).max - 1);
        lastInput = x;
        lastOutput = sm.increment(x);
        wasCalled = true;
    }

    /// @notice Invariant: if called, output == input + 1
    function invariant_OutputEqualsInputPlusOne() public view {
        if (wasCalled) {
            assertEq(lastOutput, lastInput + 1);
        }
    }

    /// @notice Invariant: output is always greater than input (for valid inputs)
    function invariant_OutputGreaterThanInput() public view {
        if (wasCalled) {
            assertGt(lastOutput, lastInput);
        }
    }
}

// =========================================================
// HALMOS SYMBOLIC TESTS — for formal verification
// halmos --match-contract SimpleMathHalmosTest
// Requires: pip install halmos
// =========================================================

contract SimpleMathHalmosTest is Test {
    SimpleMath public sm;

    function setUp() public {
        sm = new SimpleMath();
    }

    /// @notice Symbolic: for all x < max, increment(x) == x + 1
    /// Halmos will verify this holds for ALL possible uint256 values
    function check_Increment_AlwaysReturnsInputPlusOne(uint256 x) public view {
        if (x < type(uint256).max) {
            assert(sm.increment(x) == x + 1);
        }
    }

    /// @notice Symbolic: increment(max) always reverts
    function check_Increment_MaxAlwaysReverts() public {
        vm.expectRevert();
        sm.increment(type(uint256).max);
    }

    /// @notice Symbolic: result is always strictly greater than input
    function check_Increment_ResultExceedsInput(uint256 x) public view {
        if (x < type(uint256).max) {
            uint256 result = sm.increment(x);
            assert(result > x);
        }
    }

    /// @notice Symbolic: result - input == 1 always
    function check_Increment_DeltaIsOne(uint256 x) public view {
        if (x < type(uint256).max) {
            uint256 result = sm.increment(x);
            assert(result - x == 1);
        }
    }
}
