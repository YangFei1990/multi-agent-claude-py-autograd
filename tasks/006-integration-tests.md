# Task 006: Integration and Transformer Tests

## Description
Implement comprehensive end-to-end tests including a full transformer model to verify the entire autograd system works correctly for complex neural networks.

## Dependencies
- All previous tasks (000-005) must be completed first

## Timeout
1200

## Files to Create/Modify
- `tests/test_transformer.py`
- `tests/test_integration.py`

## Requirements

**Transformer Test (`tests/test_transformer.py`):**
Build a small transformer model with:
- 2 transformer layers
- 4 attention heads
- Embedding dimension of 64
- Components to include:
  - Multi-head self-attention with Q/K/V projections
  - Scaled dot-product attention with Softmax
  - Output projection
  - LayerNorm after attention
  - Feed-forward network (Linear → ReLU → Linear)
  - Residual connections around attention and FFN
  - LayerNorm after FFN

Test procedure:
1. Implement transformer using our autograd Tensors and operations
2. Build identical model in native PyTorch
3. Copy weights from our model to PyTorch model (same numpy data)
4. Run same input through both models
5. Verify forward outputs match (allclose with 1e-5 tolerance)
6. Run backward() on both models
7. Verify all gradients match exactly (allclose with 1e-5 tolerance)

**Integration Tests (`tests/test_integration.py`):**
- Test training loop: Train the transformer on a small sequence task for 5-10 steps
- Verify loss decreases over training steps
- Test complex computational graphs with multiple branches
- Test memory efficiency (no gradient leaks)
- Test various combinations of operations
- Test gradient clipping functionality
- Test that our autograd can handle real-world model architectures

**Additional Requirements:**
- Use realistic initialization for weights
- Test with batch size > 1
- Test with sequence length > 1
- Include positional encoding if needed
- Ensure all transformer components use our ops (Softmax, LayerNorm critical)

## Tests to Write
- `tests/test_transformer.py`:
  - `test_transformer_forward` - compare forward pass with PyTorch
  - `test_transformer_backward` - compare all gradients with PyTorch
  - `test_attention_mechanism` - verify attention scores sum to 1
  - `test_residual_connections` - verify residuals work correctly

- `tests/test_integration.py`:
  - `test_training_loop` - train for multiple steps, verify loss decreases
  - `test_complex_graph` - test with branching, merging paths
  - `test_memory_efficiency` - verify no gradient accumulation bugs
  - `test_gradient_flow` - verify gradients flow through entire model

## Acceptance Criteria
- [ ] Transformer forward pass matches PyTorch exactly
- [ ] All transformer gradients match PyTorch exactly
- [ ] Training loop successfully reduces loss
- [ ] Complex graphs compute correct gradients
- [ ] No memory leaks or gradient accumulation bugs
- [ ] All integration tests pass
- [ ] System can handle real transformer architectures