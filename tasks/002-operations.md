# Task 002: Operations Library

## Description
Implement all concrete Function subclasses for supported operations including arithmetic, linear algebra, reductions, activations, normalization, and shape operations.

## Dependencies
- Task 001 (Function base class) must be completed first

## Timeout
1200

## Files to Create/Modify
- `src/ops.py`
- `tests/test_ops.py`

## Requirements
Implement the following operations as Function subclasses:

**Arithmetic Operations:**
- `Add` - element-wise addition
- `Sub` - element-wise subtraction
- `Mul` - element-wise multiplication
- `Div` - element-wise division
- `Neg` - negation
- `Pow` - power operation

**Linear Algebra:**
- `MatMul` - matrix multiplication

**Reductions:**
- `Sum` - sum reduction (with optional axis and keepdims)
- `Mean` - mean reduction (with optional axis and keepdims)

**Activations:**
- `ReLU` - Rectified Linear Unit
- `Sigmoid` - sigmoid activation
- `Tanh` - hyperbolic tangent
- `Softmax` - softmax normalization (critical for transformers)

**Normalization:**
- `LayerNorm` - layer normalization (critical for transformers)

**Shape Operations:**
- `Reshape` - reshape tensor
- `Transpose` - transpose tensor

Each operation must:
- Implement `forward(ctx, *inputs)` with correct computation
- Save necessary values in ctx for backward pass
- Implement `backward(ctx, grad_output)` with correct gradient math
- Handle broadcasting where appropriate
- Match PyTorch's behavior exactly

## Tests to Write
- `tests/test_ops.py`:
  - For each operation, test forward output against PyTorch
  - For each operation, test backward gradients against PyTorch using `torch.autograd.grad()`
  - Use `torch.allclose()` with tolerance of 1e-5
  - Test edge cases (broadcasting, different shapes, etc.)
  - Special attention to Softmax numerical stability
  - Special attention to LayerNorm with epsilon parameter
  - Test Reshape and Transpose preserve gradients correctly

## Acceptance Criteria
- [ ] All arithmetic operations match PyTorch forward and backward
- [ ] MatMul handles 2D and batched operations correctly
- [ ] Sum and Mean handle axis and keepdims parameters
- [ ] All activation functions match PyTorch exactly
- [ ] Softmax is numerically stable and matches PyTorch
- [ ] LayerNorm matches PyTorch with proper normalization
- [ ] Shape operations preserve gradient flow
- [ ] All tests pass with tolerance of 1e-5