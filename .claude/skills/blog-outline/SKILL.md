---
name: blog-outline
description: Turn a planned blog post's journal entries into a section-by-section outline the user writes from, with links to the code at the post's git tag. Use when the user runs /blog-outline <post number or name> or asks to outline a blog post.
---

# /blog-outline <post>

Build an outline for one post in `journal/SERIES.md` from the journal entries mapped to it. The user writes the post; this gives them structure and makes sure nothing from the journal gets lost. Don't write prose paragraphs. Bullets only.

## Steps

1. **Find the post.** Match the argument (number like `2`, or part of the title) against `journal/SERIES.md`. If it's ambiguous or missing, list the posts and ask.
2. **Read its journal entries** (the "Journal entries" column). If there are none, stop and say so. Suggest running `/journal` after the next working session on that topic.
3. **Find the code reference.** If the post's "Tag" column has a tag and it exists (`git tag -l`), link files as `https://github.com/Mayurbn29/homelab/blob/<tag>/<path>`. If there's no tag yet, link against the current commit SHA and note that a `blog/NN-slug` tag should be created before publishing.
4. **Write the outline** to `journal/outlines/<NN>-<slug>.md` (overwrite if it exists, after telling the user) using the template below:
   - Lead with the problem or motivation, not the tooling.
   - Order sections the way a reader would follow along and reproduce it, which isn't always the order things happened in.
   - Every error/fix from the journal becomes either a "gotcha" callout in the relevant section or an explicit "dropped" note at the bottom. Nothing silently disappears.
   - For each section, list the snippets worth showing (file + line range or command), with links.
   - Carry over any "unverified / from memory" markers from the journal into a **Fact-check before publishing** list.
5. **Report** the file path and the proposed section headings. Don't change the post's status in `SERIES.md` unless the user asks.

## Template

```markdown
# Outline: <Post title>

**Post #<n>** · Journal: <entry links> · Code: <tag or SHA>

## Hook
- <the problem / why a reader cares, in 1–2 bullets>

## <Section>
- Point
- Point
- Snippet: [<file>#L10-L30](<link>), or `command`
- Gotcha: <error> → <fix>

## Wrap-up
- What works now
- What's next (link the next post in the series)

## Fact-check before publishing
- <claims marked unverified in the journal>

## Dropped from the journal
- <items deliberately left out, and why>
```
