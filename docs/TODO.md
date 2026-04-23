# pi-zsh TODO

## Now

- [ ] Replace one-shot `pi-json` execution with persistent background `pi --mode rpc`
- [ ] Keep one background pi session per shell session
- [ ] Route `## ...` prompts through the persistent RPC manager
- [ ] Preserve transcript blocks and shell history in the RPC prompt wrapper
- [ ] Add a `stop` path so the background pi session can be terminated cleanly

## Next

- [ ] Add `status` command for the background pi manager
- [ ] Add `reset` command to start a fresh pi conversation for the current shell session
- [ ] Improve zsh redraw after accept/edit/reject
- [ ] Improve transcript block selection and truncation
- [ ] Add smarter handling for `action=ask`

## Later

- [ ] Replace ad-hoc prompt wrapping with a stricter schema / prompt template
- [ ] Support steering/follow-up messages over RPC
- [ ] Support explicit slash-like commands such as `##/stop`, `##/reset`, `##/status`
- [ ] Explore terminal selection / manual attachment in addition to transcript logging
