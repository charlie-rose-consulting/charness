---
name: safe-check
description: Reviews what a planned action will touch before anything destructive, outbound or hard to undo runs, and asks for a clear go-ahead. Use when someone says "safe check", "is this safe", "what will this touch", "before you run that", "dry run", or before deleting files, overwriting data, force pushing, deploying, publishing, sending email or messages, running database changes, or spending money.
---

# Safe check

Before an action that deletes, overwrites, publishes, sends, deploys or
spends, stop and show the user exactly what it will touch. Then wait for a
clear yes. This skill applies to your own planned actions as well as to
commands the user asks about.

## Steps

1. **Name the action.** One sentence: what will run and why.
2. **List what it touches.** Be specific:
   - Files and folders: list them, with a count if there are many. Use
     read-only commands (`ls`, `find`, `git status`, `git diff --stat`) to
     check rather than guess.
   - Data: which database, table, spreadsheet or account, and roughly how
     many records.
   - People: who will receive a message, email or invite, by name or count.
   - Money: any charge, purchase or plan change, with the amount.
   - Public content: what becomes visible, and where.
3. **Say whether it can be undone, and how.** For example "files go to the
   trash", "git keeps the old commit for now", or "email cannot be unsent".
   If you are not sure, say so.
4. **Offer a safer route if one exists.** A dry-run flag, a backup or copy
   first, a draft instead of a send, a test account, a smaller batch, or
   moving files aside instead of deleting them.
5. **Ask for a go-ahead.** Ask one plain question, such as "Delete these 14
   files? They go to the trash." Do not proceed on a vague answer.

## Output format

```
Action: <one sentence>
Touches: <files, data, people, money, public content>
Undo: <how, or "cannot be undone">
Safer option: <option, or "none">
Go ahead? (yes / no)
```

## Rules for this skill

- Read-only checks are fine to run without asking. The action itself waits
  for the yes.
- One yes covers one action. Ask again for the next one.
- Never type passwords, card numbers or bank details on the user's behalf.
  Ask them to do that part themselves.
