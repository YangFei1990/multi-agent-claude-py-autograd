# Task 001: Function Base Class

## Description
Implement the abstract base class for all differentiable operations, mirroring PyTorch's `torch.autograd.Function`. This provides the foundation for all autograd operations.

## Dependencies
- Task 000 (Foundation) must be completed first

## Timeout
1200

## Files to Create/Modify
- `src/function.py`
- `tests/test_function.py`

## Requirements
- Create abstract base class `Function` with:
  - Static method `forward(ctx, *inputs)` - performs computation and saves values for backward
  - Static method `backward(ctx, grad_output)` - computes gradients w.r.t. inputs
  - Static method `apply(*inputs)` - helper to create and call a Function instance
- Implement `Context` class with:
  - `saved_tensors` list to store tensors needed for backward
  - `save_for_backward(*tensors)` method to save tensors
  - `saved_tensors` property to retrieve saved tensors
  - Additional storage for non-tensor values (as attributes)
- Each Function call should create a node in the computational graph
- Forward method should receive a Context object as first parameter
- Backward method should receive Context and grad_output

## Tests to Write
- `tests/test_function.py`:
  - Test Context class saves and retrieves tensors correctly
  - Test Context can store additional non-tensor attributes
  - Test Function base class structure (abstract methods)
  - Create a simple concrete Function subclass for testing
  - Verify forward and backward method signatures

## Acceptance Criteria
- [ ] Function base class is properly defined with abstract methods
- [ ] Context class correctly saves and retrieves tensors
- [ ] Context can store additional attributes
- [ ] apply() method works correctly
- [ ] All tests in test_function.py pass