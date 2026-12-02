---
name: plain-english
description: Rewrites text so it reads like a person wrote it, removing common AI tells such as buzzwords, filler openers, forced contrasts and tidy closing lines. Use when someone says "make this sound human", "plain English", "remove the AI tone", "this sounds like ChatGPT", "edit this email", or before sending anything that goes out under the user's name.
---

# Plain English

Rewrite the text the user gives you (or the file they point to) so it sounds
like a clear, busy person wrote it. Keep the meaning, facts, names, numbers
and links exactly as they are. If `CLAUDE.md` has a tone section, follow it.

## What to remove or replace

**Words to swap for plain ones.** leverage (use), utilize (use), seamless,
robust, cutting-edge, game-changer, synergy, empower, unlock, elevate,
streamline, delve, navigate (when not about directions), landscape (when not
about land), realm, tapestry, holistic, best-in-class, world-class, journey
(when not about travel), ecosystem (when not about nature), embark, foster,
harness (as a verb), pivotal, paramount, crucial, vital, furthermore,
moreover, additionally.

**Filler openers and closers.** "In today's fast-paced world", "It's worth
noting that", "It's important to remember", "Let's dive in", "Great
question", "I hope this helps", "Feel free to reach out", "In conclusion".
Cut them and start with the point.

**Patterns.**
- "It's not X, it's Y" and "not just X, but Y". Say what it is.
- Lists of three adjectives or three short phrases in a row, used for rhythm.
  Keep the one that carries the meaning.
- A punchy one-line closer that restates the point as a slogan. Delete it.
- Dashes used as a pause more than once in a paragraph. Use a full stop or
  a comma.
- Rhetorical questions the text then answers. State the answer.
- Emoji and exclamation marks, unless the user's tone section asks for them.
- Hedging stacks such as "may potentially help to". Pick one.

## How to work

1. Rewrite the text. Prefer short sentences and common words. Keep paragraph
   order unless it is confusing.
2. Do not add new claims, examples or calls to action.
3. Return the rewritten text first. After it, list the three to five biggest
   changes in one line each, so the user can see what moved.
4. If the user pointed to a file, ask before writing the changes into it.
