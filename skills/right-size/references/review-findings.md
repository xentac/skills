# What a review finding must show

A reviewer who is told to find problems will find some. This rule keeps
guesses from costing the user time.

Paste the block into the brief of every reviewer. When the `code-review` skill
runs the review, add it to the briefs of both its subagents.

```markdown
**Findings**

- Prove each finding with a failing test, a command and its output, or a
  measured difference. Run it in your own copy of the code, never against a
  live service or with real keys.
- For the meaning of a term, privacy, or a documented standard, quote the rule
  and the line that breaks it instead.
- Mark anything else "by reading only". It doesn't block.
- Exception: report a possible leak of secrets or private data first, even
  when you can't prove it. Give file:line, never the value.
- A code smell is a judgement call. Quote the code. It doesn't block.
- "No findings" is a valid result. Say what you checked.
```

## Handling the report

- **Proven:** fix it, or file it.
- **Possible leak:** settle it before anything is pushed or published.
- **By reading only:** read the code and the spec behind it once. Then prove
  it, or list it in one line in the closing comment. Don't change code for a
  guess, and don't pass it to the user as a fault.
