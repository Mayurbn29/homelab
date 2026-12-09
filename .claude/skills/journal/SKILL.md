---
name: journal
description: Write today's homelab journal entry from the current session (what was done, commands, errors and fixes, decisions, open questions, blog-worthy notes) and link it in journal/SERIES.md. Use when the user runs /journal or asks to log, journal, or capture the session for the blog.
---

# /journal

Capture the current session as a raw journal entry for the blog series. Journal entries are working notes, not blog posts: the user writes the posts from them. Optimise for completeness and accuracy, not polish.

## Steps

1. **Pick the file.** `journal/YYYY-MM-DD-<slug>.md`, using today's date and a 2–5 word kebab-case slug for the session's main topic. If an entry for the same topic already exists today, append a new `## Update HH:MM` section to it instead of creating a second file.
2. **Work out which post it feeds.** Read `journal/SERIES.md` and pick the matching post number. If nothing fits, say so and suggest a new row rather than forcing it.
3. **Write the entry** using the template below. Pull everything from this session's conversation and tool output. Rules:
   - Exact commands, copied, not paraphrased. Strip secrets, tokens, keys, real passwords and the user's email; replace with `<redacted>`.
   - Errors: the real error text (trimmed), what caused it, what fixed it. Dead ends count, they're the most useful part for the blog.
   - Decisions: what was chosen, what was rejected, and why.
   - Mark anything unverified (from memory, not checked this session) as such.
   - Skip sections that have nothing in them rather than writing "N/A".
4. **Update `journal/SERIES.md`:** add the entry to the post's "Journal entries" column. Don't change a post's status unless the user says so.
5. **Update `CLAUDE.md`** "Project plan & status" if the session completed a step or made a decision that isn't recorded there yet.
6. **Don't commit.** Show the user the file path and a 2–3 line summary, and let them review it.

Screenshots: if the user mentions one, reference it as `assets/<date>-<name>.png` and remind them to save it there.

## Template

```markdown
# YYYY-MM-DD — <Title>

**Post:** #<n> (<short post name>)

## Goal

## What was done

## Commands

## Errors and fixes

## Decisions and why

## Open questions

## Blog-worthy
```
