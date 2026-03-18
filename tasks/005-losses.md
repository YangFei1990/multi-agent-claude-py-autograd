# Task 005: Loss Functions

## Description
Implement common loss functions built on top of the operations library. These combine multiple operations to compute losses that can be backpropagated through.

## Dependencies
- Task 002 (Operations) must be completed first
- Task 003 (Tensor) must be completed first

## Timeout
1200

## Files to Create/Modify
- `src/losses.py`
- `tests/test_losses.py`

## Requirements
Implement the following loss functions:

**MSELoss (Mean Squared Error):**
- Function: `mse_loss(predictions, targets, reduction='mean')`
- Compute: `(predictions - targets)^2`
- Support reduction modes: 'mean', 'sum', 'none'
- Return a Tensor with grad_fn so backward() propagates through entire graph

**CrossEntropyLoss:**
- Function: `cross_entropy_loss(logits, targets, reduction='mean')`
- Combine softmax and negative log likelihood
- Handle integer targets (class indices)
- Numerically stable implementation
- Support reduction modes: 'mean', 'sum', 'none'
- Return a Tensor with grad_fn

**Implementation notes:**
- Build losses using existing operations from ops.py
- Don't create new Function classes, compose existing ones
- Ensure numerical stability (especially for CrossEntropyLoss)
- Match PyTorch's loss function behavior exactly

## Tests to Write
- `tests/test_losses.py`:
  - Test MSELoss forward computation against PyTorch
  - Test MSELoss backward gradients against PyTorch
  - Test CrossEntropyLoss forward computation against PyTorch
  - Test CrossEntropyLoss backward gradients against PyTorch
  - Test different reduction modes
  - Test with various batch sizes and dimensions
  - Test numerical stability of CrossEntropyLoss
  - Use torch.allclose() with tolerance of 1e-5
  - Test that losses return tensors with proper grad_fn

## Acceptance Criteria
- [ ] MSELoss matches PyTorch for all reduction modes
- [ ] CrossEntropyLoss matches PyTorch for all reduction modes
- [ ] Both losses properly integrate with autograd system
- [ ] Numerical stability for CrossEntropyLoss
- [ ] Gradients flow correctly through loss functions
- [ ] All tests pass with tolerance of 1e-5