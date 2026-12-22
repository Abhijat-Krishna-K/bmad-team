# BMad, once for the team

**One shared checkout. Many codebases. No copied skill files in application repositories.**

This repository is the team's BMad installation for Devin on Windows. It holds the
skills and shared BMad configuration in one place. Each developer clones it once,
then runs a small PowerShell script for each codebase where they want to use BMad.
The script creates a local junction for skill discovery and points that codebase
to this workspace through Git's local configuration.

> [!IMPORTANT]
> This repository is not your application repository. Do not install or copy the
> shared skills into each codebase. The local junction and Git setting are not
> committed to the application's history.

## At a glance

| In the shared `bmad-team` checkout | In each application checkout |
| --- | --- |
| `.agents/skills/` - installed BMad skills | `.devin/skills/` - local junction to those skills |
| `_bmad/` - team configuration and runtime scripts | `.git/config` - local `bmad.workspace` pointer |
| `link-bmad.ps1` - setup script | `.git/info/exclude` - local junction ignore rule |
| `skills-lock.json` - installed skill versions | Project code and any project-specific work |

The `.devin/skills` and `.windsurf/skills` links *inside this shared checkout* are
machine-specific and intentionally not committed. `.agents/skills` is the
portable, versioned source used by the linking script.

## Get started (Windows + Devin)

You need Git, PowerShell, access to this GitHub repository, and a local Git
checkout of the codebase. Run these commands in **PowerShell**; no administrator
rights are needed to create a junction.

### 1. Clone the shared workspace once

```powershell
$tools = Join-Path $HOME 'tools'
New-Item -ItemType Directory -Path $tools -Force | Out-Null
$bmad = Join-Path $tools 'bmad-team'
git clone --branch develop https://github.com/Abhijat-Krishna-K/bmad-team.git $bmad
```

If you already cloned it elsewhere, set `$bmad` to that checkout's path
instead. The script works from wherever the shared repository is cloned.

### 2. Link a codebase

```powershell
$code = 'C:\path\to\your-codebase'  # Change this to the Git repository root
& (Join-Path $bmad 'link-bmad.ps1') -Codebase $code
```

Run step 2 for each codebase. The script checks that the shared skills exist
and that the target is a Git checkout. It is safe to rerun when `.devin/skills`
already points to this checkout, but never replaces a different directory or
link. If PowerShell blocks unsigned scripts, review the script and run it with
a process-only execution-policy override:

```powershell
$script = Join-Path $bmad 'link-bmad.ps1'
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script -Codebase $code
```

### 3. Verify and open the project

```powershell
Test-Path (Join-Path $code '.devin\skills\bmad\SKILL.md')  # True
git -C $code config --local --get bmad.workspace          # Your shared checkout
git -C $code status --short                                # No junction listed
```

Open the codebase in Devin (start a new chat if it was already open) and ask
the BMad Agent for help. The skills are read through the junction, not copied
into the codebase.

## How the link works

```text
your-codebase/.devin/skills/  --junction-->  bmad-team/.agents/skills/
your-codebase/.git/config    --local---->  bmad.workspace = path to bmad-team
your-codebase/.git/info/exclude            ignores /.devin/skills/
```

The junction lets Devin discover skills inside the application checkout.
`bmad.workspace` tells BMad where to find the shared `_bmad/` configuration.
These are separate mechanisms: the script does **not** link or create an
`_bmad/` folder inside the application checkout, and it does not install new
skills. `.git/info/exclude` and `.git/config` are local to each clone, so each
developer runs the script on their own machine.

If a codebase already contains its own `_bmad/`, BMad can use that local
configuration in addition to or ahead of shared workspace settings. Review
its configuration before assuming the shared defaults are active; do not
delete an existing project setup just to run this script.

## What is shared (and what is not)

- **Shared:** versioned skills, `_bmad/config.toml`, runtime scripts, and any
  team rules intentionally committed under `_bmad/custom/`.
- **Personal:** `*.user.toml` files under `_bmad/custom/` are gitignored. Keep
  individual preferences and state there, not in team configuration.
- **Planning output:** `_bmad-output/` is ignored by this repository. PRDs,
  stories, and other generated artifacts are not published with the skills.
  Decide separately where your team stores and versions project deliverables.
- **Application codebases:** the linking script changes only their local
  junction, `.git/info/exclude`, and `.git/config`. It does not change their
  tracked source files.

The shared workspace is configured for `polyrepo`. A change to its committed
`_bmad/` settings affects everyone who pulls that change. Project-specific
settings need their own deliberate scope rather than editing the team default
for one codebase.

## Keeping current

From an existing shared checkout:

```powershell
git -C $bmad switch develop
git -C $bmad pull --ff-only
```

Existing junctions point at the checkout, so updated skill files become
available without relinking. Reopen the project or start a new Devin chat if
the running session still shows an older skill list. Maintainers should
update the shared installation here and commit changes to `develop`; teammates
then pull them.

## Common snags

| Symptom | What to check |
| --- | --- |
| `Already exists: ...\.devin\skills` | The directory or junction points somewhere else. Inspect it first; the script will not replace it. |
| `Not a Git codebase` | Pass the path to a local Git checkout, preferably its repository root. |
| `Shared skills not found` | Verify that `$bmad` points to a complete clone of this repository on `develop`. |
| Skills do not appear in Devin | Check the `Test-Path` command above, then reopen the codebase or start a new chat. |
| Project settings differ from the team defaults | Check whether the codebase has its own `_bmad/`; local configuration can take precedence. |

This script currently targets **Windows + Devin**. Other IDEs and operating
systems may use different skill-discovery paths or linking mechanisms.
