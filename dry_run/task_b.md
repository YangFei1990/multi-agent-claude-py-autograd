# Task 002: Calculator Module

## Description
Create a calculator utility module.

## Dependencies
None

## Timeout
1200

## Files to Create/Modify
- `src/calc.py`
- `tests/test_calc.py`

## Requirements
- Create a function `subtract(a, b)` that returns `a - b`
- Create a function `divide(a, b)` that returns `a / b` (raise `ValueError` if `b` is zero)

## Tests to Write
- `tests/test_calc.py`:
  - Test `subtract` with positive integers
  - Test `subtract` with floats
  - Test `divide` with positive integers
  - Test `divide` raises `ValueError` on zero divisor

## Acceptance Criteria
- [ ] `src/calc.py` exists with `subtract` and `divide` functions
- [ ] `tests/test_calc.py` exists and all tests pass
- [ ] `./run_tests.sh` passes
