# Search turns survive the follow-up request

done-when: a web search renders as a search part, and the next message still completes
provider: not observed on this rebase. The earlier round had no Gemini key, so no Gemini process was started.

## search-renders required
send: Search the web for the weather in Lisbon tomorrow
setup: signed in, web_search enabled
wire: 200, tool web_search, finish, no 400
screen: a search part, no raw agent 400

## replay-keeps-signature required
send: And the day after?
setup: same session, immediately after search-renders (`chat_eval send --session <id>`)
wire: 200, finish, no thought_signature error
screen: assistant text, no raw agent 400

## Evidence

### tool-replay round 1
prompt: Search the web for the weather in Lisbon tomorrow
wire: blocked, no request. `GOOGLE_GEMINI_API_KEY` and `GEMINI_API_KEY` were unset.
screen: not opened. No Gemini server was started.
result: blocked
change: parser keeps a signature on the tool call, inside `function`, or on `delta` beside `tool_calls`, and does not retry a `thought_signature` 400 with tools removed. Signed calls are stored with `call_id` and replayed on the next turn.

### tool-replay round 1 replay
prompt: And the day after?
wire: not sent. Same block as search-renders.
screen: not opened
result: blocked
change: same as round 1. Not a pass.

### port onto main
The same behavior now sits on `server/ruliad` and `packages/ruliad_*` after rebasing onto `origin/main`. Single-turn `extra_content.google.thought_signature` handling that was already on main is unchanged. Live search-renders and replay-keeps-signature were not re-run for the port. A recorded 2026-10-14 capture of the same OpenAI-compat endpoint (model `gemini-3.1-flash-lite`, not `gemini-3-flash-preview`) puts the signature at `choices[0].delta.tool_calls[0].extra_content.google.thought_signature`. That tool call has no `index`.
