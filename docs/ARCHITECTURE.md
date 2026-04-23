# pi-zsh architecture

## Goal

Keep the user in zsh while `pi` runs headlessly and returns structured suggestions.

## Recommended runtime shape

### Shell owns UX

zsh is responsible for:

- detecting `## ` triggers
- gathering shell context
- calling the helper with JSON input
- rendering the response inline
- asking for accept / edit / reject
- executing the accepted shell command

### pi owns intelligence

`pi` is responsible for:

- interpreting the user intent
- using the provided shell context
- suggesting the next shell command
- explaining why that command is appropriate
- asking for clarification when needed

## Integration options

### Option A: `pi --mode json`

Pros:
- simple subprocess model
- easy one-shot runs
- no long-lived transport

Cons:
- emits event stream, not request/response commands
- multi-turn continuity is awkward
- structured responses depend on prompting discipline

### Option B: `pi --mode rpc`

Pros:
- true headless stdin/stdout protocol
- natural fit for a long-lived shell session
- supports multi-turn prompts, steering, follow-ups, and session state
- best path for later richer UX

Cons:
- client implementation is more involved
- requires a small JSONL transport layer

## Recommendation

Use a phased approach:

1. **Phase 1**: one-shot helper using JSON mode or a mock backend to validate shell UX
2. **Phase 2**: switch helper internals to `pi --mode rpc`
3. **Phase 3**: keep a persistent per-shell agent session and support multi-turn refinement

## Current prototype status

Today the project is validating:

- zsh trigger interception
- shell context capture
- helper invocation
- development scripts for fast iteration

The next milestone is a structured helper contract that returns machine-readable output.
