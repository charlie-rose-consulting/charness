---
name: handoff
description: Saves a short HANDOFF.md at the end of a work session so the next session can pick up where this one stopped. Use when someone says "handoff", "wrap up", "save where we are", "I'm done for today", "end of session", or "pick up later". Also use at the start of a session when someone says "pick up where we left off" or "what were we doing", to read the last handoff.
---

# Handoff

A Claude Code session forgets everything when it ends. This skill writes a
short state file so the next session starts with the right context.

## Saving a handoff

1. Look back over this session. Work out:
   - The goal the user was working toward.
   - What got done. Name the files that changed.
   - What is still open or half finished.
   - Decisions made and the reason for each, if a reason was given.
   - The next one to three steps, specific enough to start on without
     asking.
   - Anything that is blocked and what it is waiting on.
2. If this folder is a git repository, run `git status --short` and note
   uncommitted changes. Do not commit anything unless the user asks.
3. Write `HANDOFF.md` in the current folder using this layout. Replace the
   previous handoff; the file holds only the latest one.

   ```markdown
   # Handoff

   Saved: <date and time>

   ## Goal
   <one or two sentences>

   ## Done this session
   - <item, with file names>

   ## Open
   - <item>

   ## Decisions
   - <decision>: <reason>

   ## Next steps
   1. <step>

   ## Blocked
   - <item and what it waits on, or "Nothing">
   ```

4. Keep it under about 40 lines. Leave out passwords, keys, tokens and other
   secrets, even if they came up in the session.
5. Tell the user the file was saved and show the "Next steps" list.

## Picking up from a handoff

1. Read `HANDOFF.md` in the current folder. If there is none, say so.
2. Summarise it in three to five lines: the goal, where things stand, and the
   first next step.
3. If git is in use, compare `git status` and recent commits with the handoff
   and mention anything that changed since it was saved.
4. Ask whether to start on the first next step.
