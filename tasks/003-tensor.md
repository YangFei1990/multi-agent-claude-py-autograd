# Task 003: Tensor Implementation

## Description
Implement the Tensor class as a wrapper around numpy arrays that tracks gradient computation, overloads operators, and integrates with the Function system.

## Dependencies
- Task 001 (Function base class) must be completed first
- Task 002 (Operations) must be completed first

## Timeout
1200

## Files to Create/Modify
- `src/tensor.py`
- `tests/test_tensor.py`

## Requirements
Implement the `Tensor` class with:

**Core attributes:**
- `.data` - numpy array containing the actual data
- `.grad` - accumulated gradient (initially None)
- `.requires_grad` - boolean flag for gradient tracking
- `.grad_fn` - reference to the Function that created this tensor (None for leaf tensors)
- `.is_leaf` - property indicating if this is a leaf tensor

**Operator overloading:**
- `__add__`, `__radd__` - calls Add operation
- `__sub__`, `__rsub__` - calls Sub operation
- `__mul__`, `__rmul__` - calls Mul operation
- `__truediv__`, `__rtruediv__` - calls Div operation
- `__neg__` - calls Neg operation
- `__pow__` - calls Pow operation
- `__matmul__` - calls MatMul operation
- `.T` property - calls Transpose operation

**Methods:**
- `sum(axis=None, keepdims=False)` - calls Sum operation
- `mean(axis=None, keepdims=False)` - calls Mean operation
- `reshape(*shape)` - calls Reshape operation
- `transpose(axes=None)` - calls Transpose operation
- `relu()` - calls ReLU operation
- `sigmoid()` - calls Sigmoid operation
- `tanh()` - calls Tanh operation
- `softmax(axis=-1)` - calls Softmax operation
- `layer_norm(normalized_shape, eps=1e-5)` - calls LayerNorm operation
- `detach()` - returns new Tensor with same data but no grad tracking
- `zero_grad()` - sets gradient to zero

**Factory methods (module-level functions):**
- `tensor(data, requires_grad=False)` - create from array/list
- `zeros(*shape, requires_grad=False)` - create zeros tensor
- `ones(*shape, requires_grad=False)` - create ones tensor
- `randn(*shape, requires_grad=False)` - create random normal tensor

**Integration:**
- When operations are called, use the corresponding Function from ops.py
- Track the computational graph through grad_fn
- Handle requires_grad propagation (output requires_grad if any input does)

## Tests to Write
- `tests/test_tensor.py`:
  - Test tensor creation from various data types
  - Test factory methods (zeros, ones, randn)
  - Test all operator overloads create correct grad_fn
  - Test requires_grad propagation
  - Test is_leaf property
  - Test gradient accumulation
  - Test detach() breaks gradient flow
  - Test zero_grad() clears gradients
  - Compare behavior with PyTorch tensors

## Acceptance Criteria
- [ ] Tensor class properly stores data, grad, requires_grad, and grad_fn
- [ ] All operators correctly call Function operations
- [ ] Factory methods create tensors correctly
- [ ] requires_grad propagates through operations
- [ ] is_leaf property works correctly
- [ ] Integration with Function system works
- [ ] All tests pass