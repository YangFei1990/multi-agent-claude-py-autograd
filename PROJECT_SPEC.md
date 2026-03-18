# Project Specification

## What to Build
This project is aimed to build a customized autograd system to simulate Pytorch's autograd. Pytorch uses loss.backward() or `torch.autograd.backward` to invoke the back propogation using Pytorch's C++ autograd backend. Instead, we want to implement a pure python based autograd system that can achieve the same backward capability. Essentially, we want to offer APIs like `backward(tensor, grad=None)` to start the backward progress.

## Tech Stack
Pytorch, Python

## Components

### 1. Tensor (`src/tensor.py`)
A wrapper around raw data (numpy arrays) that tracks gradient computation.
- Stores `.data` (numpy array), `.grad` (accumulated gradient), `.requires_grad` (bool)
- Stores `.grad_fn` — a reference to the Function that created this tensor (None if user-created)
- Overloads operators (`+`, `-`, `*`, `@`, etc.) to call autograd Functions instead of raw numpy ops
- Provides factory methods: `tensor()`, `zeros()`, `ones()`, `randn()`

### 2. Function Base Class (`src/function.py`)
Abstract base class for all differentiable operations. Mirrors `torch.autograd.Function`.
- `forward(ctx, *inputs)` — performs the computation, saves values needed for backward in `ctx`
- `backward(ctx, grad_output)` — computes gradients w.r.t. each input given the upstream gradient
- `ctx` (context) object stores tensors/values saved during forward for use in backward
- Each Function call creates a node in the computational graph

### 3. Operations Library (`src/ops.py`)
Concrete Function subclasses for each supported operation:
- Arithmetic: Add, Sub, Mul, Div, Neg, Pow
- Linear algebra: MatMul
- Reductions: Sum, Mean
- Activations: ReLU, Sigmoid, Tanh, Softmax
- Normalization: LayerNorm
- Shape: Reshape, Transpose
- Each implements `forward()` and `backward()` with correct gradient math
- Softmax and LayerNorm are critical for transformer support

### 4. Backward Engine (`src/backward.py`)
The core backward propagation logic. Public API: `backward(tensor, grad=None)`.
- Builds a topological ordering of the computational graph starting from the output tensor
- Walks the graph in reverse topological order
- At each node, calls `Function.backward()` with the accumulated upstream gradient
- Accumulates gradients for tensors used multiple times (gradient accumulation)
- Handles the initial gradient (defaults to 1.0 for scalar outputs)

### 5. Loss Functions (`src/losses.py`)
Common loss functions built on top of the operations library:
- MSELoss (mean squared error)
- CrossEntropyLoss (softmax + negative log likelihood)
- Each returns a Tensor with a `grad_fn`, so calling `backward()` on the loss propagates through the entire graph

## How Components Connect

```
User code                         Autograd internals
─────────                         ──────────────────
x = Tensor([1,2,3])              # Leaf tensor, requires_grad=True
w = Tensor([0.1,0.2,0.3])       # Leaf tensor, requires_grad=True
        │
        ▼
z = x @ w                        # Calls MatMul.forward(ctx, x, w)
        │                         # Returns new Tensor with grad_fn=MatMul
        ▼
a = relu(z)                       # Calls ReLU.forward(ctx, z)
        │                         # Returns new Tensor with grad_fn=ReLU
        ▼
loss = mse_loss(a, target)        # Calls MSE.forward(ctx, a, target)
        │                         # Returns scalar Tensor with grad_fn=MSE
        ▼
backward(loss)                    # Backward engine:
                                  #   1. Topological sort: [MSE, ReLU, MatMul]
                                  #   2. MSE.backward(ctx, grad=1.0) → grad_a
                                  #   3. ReLU.backward(ctx, grad_a) → grad_z
                                  #   4. MatMul.backward(ctx, grad_z) → grad_x, grad_w
                                  #   5. x.grad = grad_x, w.grad = grad_w
```

### Transformer forward pass through our autograd:
```
Input (Tensor)
    │
    ├─► Q = input @ W_q          (MatMul)
    ├─► K = input @ W_k          (MatMul)
    ├─► V = input @ W_v          (MatMul)
    │
    ├─► scores = Q @ K.T         (MatMul + Transpose)
    ├─► scores = scores / sqrt(d) (Div)
    ├─► attn = softmax(scores)   (Softmax)
    ├─► out = attn @ V           (MatMul)
    │
    ├─► out = out @ W_o          (MatMul)
    ├─► out = out + input        (Add — residual connection)
    ├─► out = layernorm(out)     (LayerNorm)
    │
    ├─► ff = out @ W_1           (MatMul)
    ├─► ff = relu(ff)            (ReLU)
    ├─► ff = ff @ W_2            (MatMul)
    ├─► ff = ff + out            (Add — residual connection)
    ├─► ff = layernorm(ff)       (LayerNorm)
    │
    └─► loss = cross_entropy(ff, target)
```
Every step above creates a node in the computational graph.
`backward(loss)` walks the entire chain in reverse, computing gradients for all W_q, W_k, W_v, W_o, W_1, W_2, and LayerNorm parameters.

### Data flow:
- **Forward**: Tensor → ops.py Functions → new Tensors (each pointing back to its grad_fn)
- **Backward**: backward.py walks grad_fn chain in reverse → calls each Function.backward() → accumulates .grad on leaf Tensors

### File dependencies:
- `tensor.py` imports from `function.py` (for Function base class) and `ops.py` (to wire operators)
- `ops.py` imports from `function.py` (subclasses Function)
- `backward.py` imports from `tensor.py` (to walk the graph)
- `losses.py` imports from `ops.py` and `tensor.py` (combines operations into loss functions)

```
function.py  ◄── ops.py  ◄── losses.py
     ▲               ▲
     │               │
tensor.py ──────────┘
     ▲
     │
backward.py
```

## Testing
- **Env**: use Python venv `/Users/fewu/Documents/venv` 
- **Framework**: pytest (`python -m pytest tests/ -v`)
- **Gradient correctness**: For every operation, compare our gradients against PyTorch's autograd using `torch.autograd.grad()`. Use `torch.allclose()` with a tolerance of 1e-5.
- **Unit tests per component**:
  - `tests/test_tensor.py` — tensor creation, operator overloading, requires_grad tracking
  - `tests/test_ops.py` — each operation's forward output and backward gradients vs PyTorch (including Softmax, LayerNorm, Reshape, Transpose)
  - `tests/test_backward.py` — topological sort, gradient accumulation, multi-path graphs
  - `tests/test_losses.py` — loss functions forward and backward vs PyTorch
- **End-to-end transformer test**: `tests/test_transformer.py`
  - Build a small transformer model (2 layers, 4 attention heads, embed dim 64) using our autograd Tensors and operations
  - Build the identical model in native PyTorch with the exact same weights (copy numpy data into torch tensors)
  - Run the same input through both models
  - Verify forward outputs match exactly (`allclose` with tolerance 1e-5)
  - Run backward on both, verify all gradients match exactly (`allclose` with tolerance 1e-5)
  - The transformer must include: multi-head self-attention (Q/K/V projections, scaled dot-product attention with Softmax, output projection), LayerNorm, feed-forward network (linear → ReLU → linear), residual connections
- **Integration tests**: `tests/test_integration.py` — train the transformer on a small sequence-to-sequence task for a few steps using our autograd, and verify loss decreases
