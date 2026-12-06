---
name: ghostdock-browser
description: The browser on this Ghostdock VM. Use with the playwright-cli skill whenever a task needs a web page, a sign-in or a screenshot.
---

# The browser on this VM

- Drive it with `playwright-cli` (its own skill has the commands). It is set up already: don't
  pass `--headed`, `--profile` or `--config`.
- **On a desktop it opens on the desktop.** The person can watch it live in the VM's **Desktop**
  tab in Ghostdock and take over with mouse and keyboard. Say so when it helps.
- **One profile, kept on disk** (`~/.config/ghostdock-browser/profile`): a site someone signed in
  to stays signed in. For a sign-in, open the page and ask the person to sign in in the Desktop
  tab, then go on; never ask for a password in the chat.
- One browser at a time uses the profile. If `open` says it is in use, run `playwright-cli list`
  and reuse that session, or `playwright-cli close-all`.
- Screenshots and files for the person: save them inside the working folder (for Remote Control,
  `.claude/out/`), where its file viewer opens them.
