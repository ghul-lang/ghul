// The host's side of extern-wasm-host-name-shared-with-global: the
// functions the test declares extern.
export function add_one(value) { return value + 1; }
export function shout(text) { return text.toUpperCase(); }
