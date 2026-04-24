# pi-zsh TODO

## Now

- [x] Replace one-shot `pi-json` execution with persistent background `pi --mode rpc`
- [x] Keep one background pi session per shell session
- [x] Route `## ...` prompts through the persistent RPC manager
- [x] Preserve transcript blocks and shell history in the RPC prompt wrapper
- [x] Add a `stop` path so the background pi session can be terminated cleanly
- [ ] Improve zsh redraw so the original typed prompt does not leak visually
- [ ] Tighten the transient response block clearing after `y/e/n`

## Next

- [ ] Add `status` command for the background pi manager
- [ ] Add `reset` command to start a fresh pi conversation for the current shell session
- [ ] Improve transcript block selection and truncation
- [ ] Add smarter handling for `action=ask`
- [ ] Decide whether accepted commands should execute via buffer injection or a more direct shell path

## Later

- [ ] Replace ad-hoc prompt wrapping with a stricter schema / prompt template
- [ ] Support steering/follow-up messages over RPC
- [ ] Support explicit slash-like commands such as `##/stop`, `##/reset`, `##/status`
- [ ] Explore terminal selection / manual attachment in addition to transcript logging
