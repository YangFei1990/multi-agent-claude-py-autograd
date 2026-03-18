# Task 004: Backward Engine

## Description
Implement the core backward propagation engine that walks the computational graph in reverse topological order and computes gradients by calling each Function's backward method.

## Dependencies
- Task 003 (Tensor) must be completed first

## Timeout
1200

## Files to Create/Modify
- `src/backward.py`
- `tests/test_backward.py`

## Requirements
Implement the `backward(tensor, grad=None)` function with:

**Core functionality:**
- Build topological ordering of the computational graph starting from output tensor
- Walk graph in reverse topological order
- At each node, call `Function.backward()` with accumulated upstream gradient
- Handle gradient accumulation for tensors used multiple times
- Handle initial gradient (default to 1.0 for scalar outputs)
- Only compute gradients for tensors with requires_grad=True
- Clear intermediate gradients to save memory

**Graph traversal:**
- Use depth-first search to build topological ordering
- Handle cycles properly (should not exist in valid computational graphs)
- Track visited nodes to avoid reprocessing

**Gradient accumulation:**
- If a tensor is used multiple times, accumulate gradients from all paths
- Initialize leaf tensor gradients to zero if None
- Add to existing gradients (don't overwrite)

**Edge cases:**
- Handle non-scalar outputs (require grad to be provided)
- Handle detached tensors (no gradient flow)
- Handle tensors with requires_grad=False

## Tests to Write
- `tests/test_backward.py`:
  - Test simple linear chain (a -> b -> c)
  - Test branching graph (a -> b, a -> c, b+c -> d)
  - Test gradient accumulation (a used multiple times)
  - Test with complex multi-path graphs
  - Test initial gradient handling (scalar vs non-scalar)
  - Test requires_grad=False blocks gradient flow
  - Compare gradients with PyTorch for various graph structures
  - Test memory efficiency (intermediate gradients cleared)
  - Test topological ordering is correct

## Acceptance Criteria
- [ ] Correctly builds topological ordering of graph
- [ ] Walks graph in reverse topological order
- [ ] Calls Function.backward() with correct gradients
- [ ] Handles gradient accumulation correctly
- [ ] Handles initial gradient (scalar vs non-scalar)
- [ ] Only computes gradients for requires_grad=True tensors
- [ ] All tests pass with PyTorch gradient comparison