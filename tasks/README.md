# Task Breakdown for PyTorch-like Autograd System

## Overview
This project implements a pure Python autograd system that mimics PyTorch's automatic differentiation capabilities.

## Task Dependencies Graph
```
000-foundation
    ↓
001-function-base
    ↓
    ├── 002-operations
    │   ↓
    │   ├── 003-tensor ──→ 004-backward-engine
    │   │
    │   └── 005-losses
    │
    └──────────────────────→ 006-integration-tests
```

## Task Order
1. **000-foundation.md** - Must be completed FIRST (sets up project structure)
2. **001-function-base.md** - Must be completed before any operations
3. **002-operations.md** and can start after 001
4. **003-tensor.md** - Can start after 001 and 002 are done
5. **004-backward-engine.md** - Can start after 003 is done
6. **005-losses.md** - Can start after 002 and 003 are done
7. **006-integration-tests.md** - Can only start after ALL other tasks are complete

## Parallelization Strategy
- Phase 1: Complete 000 (foundation)
- Phase 2: Complete 001 (function base)
- Phase 3: Complete 002 (operations)
- Phase 4: Complete 003 (tensor)
- Phase 5: Complete 004 (backward) and 005 (losses) in parallel
- Phase 6: Complete 006 (integration tests)

## Important Notes
- Each task owns specific files - no two tasks modify the same file
- All tests must pass before committing
- Follow the specifications in PROJECT_SPEC.md
- Use PyTorch for gradient verification in tests (tolerance 1e-5)