# Guardrails

Seconds-long static checks on what you changed. CI runs the same command before the tests (`tools/ci_verify.py`).

```sh
python3 tools/guardrails.py --base HEAD          # uncommitted work, about 1 s
python3 tools/guardrails.py                      # the whole branch against origin/main
python3 tools/guardrails.py --base HEAD --test   # plus the offline tests that name the changed files
```

Changed Lua files are compiled whole. Policy rules look only at added or changed lines of shipped addon folders (not
`libs/`, `tests/`, `tools/`), so legacy code is left alone. Errors fail; warnings are for a person to judge.

| Rule | Level | Catches |
| --- | --- | --- |
| `lua-compile` | error | Lua 5.1 syntax, 200 locals, 60 upvalues |
| `upvalue-limit` | warning | a function at 55 of 60 upvalues |
| `toc-missing`, `toc-stale` | error | a new file no manifest loads; a manifest line with no file |
| `accidental-global` | error | writing a global that is not the addon's |
| `late-local` | error | reading a file local above its declaration (it is nil there) |
| `removed-api`, `unknown-api`, `unknown-event` | error | names the Forever source does not have |
| `listener-closure` | warning; error inside a combat deferral | `R:On` with an inline function |
| `combat-wait` / `combat-timer` | error / warning | waiting out combat with a loop or a timer |
| `executes-text`, `error-handler`, `esc-handler` | error | forbidden calls |
| `local-style` | warning | local colors or backdrops outside `design/` |
| `border-padding` | warning | padding by `Style.Apply` |

An exception sits on the line or the one above, names the rule and gives the reason:

```lua
_G.OtherAddonHook = hook  -- guardrail: allow accidental-global -- the other addon reads this name
```

**Not proven:** combat safety, taint, secret-value misuse, behaviour or appearance. The API check knows names, not
arguments or return values. Keep native verification for those.

A new rule needs a real mistake behind it, a failing and a passing case in `tests/test_guardrails.py`, and no noise on a
large existing diff.
