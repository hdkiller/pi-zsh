# Plan: Refactor pi-zsh Plugin

## Objective
Address prompt confusion, improve performance, and enhance the robustness of the `pi-zsh` plugin.

## Proposed Changes

### 1. `pi-zsh.plugin.zsh` Refactoring
- **Consolidate Python Calls:** Combine `_pi_zsh_make_request_json` and transcript collection into a single Python execution.
- **Improved ZLE Interaction:** 
    - Use `zle -M` for the "thinking..." indicator.
    - Ensure all agent-rendered lines are tracked and cleared accurately.
    - Fix `_pi_zsh_accept_line` to handle the buffer and screen state more cleanly.
- **Transcript Logging Efficiency:** 
    - Modify `_pi_zsh_collect_transcript_blocks` to read only the end of `raw.log` using `tail` or a seek-based approach in Python.
- **Environment Management:** 
    - Better handling of `PI_ZSH_SESSION_ID` and temporary paths.

### 2. `bin/pi-zsh-agent` Optimization
- Streamline the `mock` and `pi-json` modes to handle the consolidated request format.
- Improve error reporting when the helper fails.

### 3. Cleanup Mechanism
- Add a `zshexit` hook to clean up the RPC manager socket and runtime directory.

## Verification Plan

### Manual Verification
1.  Load the plugin in a fresh Zsh session using `./dev-zsh.sh`.
2.  Test the `## ` trigger with various prompts:
    - `## list files`
    - `## fix error above` (after a failed command)
    - `## what time is it`
3.  Verify that the agent's UI (thinking indicator, suggestions, explanations) disappears cleanly after an action is chosen (y/e/n).
4.  Check for leftover `python3` processes or orphaned RPC managers.
5.  Check the size of `.pi-zsh/raw.log` and ensure performance doesn't degrade as it grows.

### Automated Tests
- Since this is a Zsh plugin, automated testing is difficult without a heavy framework like `zunit` or `bats`. I will focus on unit testing the Python logic in the helper scripts if possible.
