# Kiosk program

The kiosk runs `main.pixi`. Every push to `main` updates its screen.

**In VS Code:** committing also pushes. About 10 seconds later, press Ctrl+Shift+B (Cmd+Shift+B on a Mac) to fetch a screenshot and Pixilang's log into `Debug/`. Press it again after about 75 seconds for a second screenshot. Each fetch replaces that folder.

**Without VS Code:**

    git push
    git fetch origin +debug:refs/remotes/origin/debug
    git restore --source=origin/debug --worktree -- Debug

**Go back one version:** `git revert --no-edit HEAD && git push`

If Pixilang reports a syntax error past the last line, look for a missing `}` further up.
