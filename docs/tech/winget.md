# winget (`tools/winget`)

Russian: [winget.ru.md](winget.ru.md).

The aim: `winget install Loglux.BlueEdit` on any Windows 10 or 11, where winget comes with the system. winget installs
from [microsoft/winget-pkgs](https://github.com/microsoft/winget-pkgs): a package there is three YAML files per
version (the manifests), added by a pull request that Microsoft's pipeline checks (installs the package in a clean
virtual machine, scans the installer) and a moderator merges. Started on 9 November 2026 with 0.4.9: pull request
[microsoft/winget-pkgs#475293](https://github.com/microsoft/winget-pkgs/pull/475293) from the fork
`loglux/winget-pkgs`, Microsoft's Contributor License Agreement accepted there (as an individual) the same day. Still
waiting for a moderator on 17 December 2026, the same pull request was moved to 0.4.11 (the 0.4.9 folder replaced by
0.4.11, the title changed), so that a first install gets the installer that no longer downloads models again; on
18 December to 0.4.12 the same way, on 19 December to 0.4.13, on 31 December to 0.4.14 (with the privacy policy the
moderator asked for, below). **Merged on 31 December 2026 with 0.4.13**, the moderator's approval coming an hour
before the 0.4.14 push to the branch; `winget show Loglux.BlueEdit` finds it. Releases after that go as update pull
requests from a branch of their own off upstream `master` (0.4.14: microsoft/winget-pkgs#522764, opened 04:55, approved by a moderator and merged
06:07 on 31 December 2026: an update took an hour, the new package seven weeks; 0.4.15: #524066, opened 04:30 on 1 January
2027, its validation stuck for a day, then approved by a moderator and merged 02:11 on 2 January). `@wingetbot run`
in a request is for the repository's maintainers: from its author the bot answers "Commenter does not have
sufficient privileges".
Manifest schema 1.28, the one winget-pkgs' pull request template asks for.

## The manifests

`tools/winget/make.py <version>` writes them into `publish-winget\manifests\l\Loglux\BlueEdit\<version>\`, the
path they have in winget-pkgs (`.\tasks.ps1 winget <version>` also runs `winget validate` on them). Only the
installer's address, SHA-256 (from the GitHub release's asset digest) and the release date change between versions;
the rest is fixed in the script.

| Field | Value | Why |
|---|---|---|
| `PackageIdentifier` | `Loglux.BlueEdit` | publisher.name, the publisher as on GitHub; it never changes once published |
| `InstallerType` | `inno` | the installer is Inno Setup ([installer.md](installer.md)); winget knows its silent switches (`/VERYSILENT /SUPPRESSMSGBOXES /NORESTART`) |
| `Scope` | `user` | the installer is per-user only (`PrivilegesRequired=lowest`): no administrator rights |
| `ProductCode`, `AppsAndFeaturesEntries` | `{6A3F1C2E-…}_is1`, BlueEdit, Vladislav Sorokin | how Programs and Features knows the installed program (Inno's AppId + `_is1`), so `winget list` and `winget upgrade` find it, also when it was installed without winget |
| `UpgradeBehavior` | `install` | the installer installs over an older version |
| `Commands` | `be` | the installer puts its folder in the user's PATH (ticked by default) |

Only the installer, not the zip: the zip would be a "portable" package, a second way to the same program with its own
PATH handling; the installer is what a user of winget expects.

A silent install with the defaults — what winget runs — downloads nothing (no checker, model or code tool is
chosen), puts `be` in PATH, adds "Open with BlueEdit" and the formula pictures module: `tasks installer-sandbox`
checks exactly that on a clean Windows, and since this page also the Programs and Features entry the manifests name.

## Words the review catches

The pipeline looks for other companies' brands in the description, as letters inside words too: "typeset" holds
"ESET", an antivirus. On #475293 that put the pull request under manual policy review (`Policy-Test-1.2`, "Targeted
Brand") until a moderator called it a false positive and waived it, twelve days later (21 November 2026). The
description now says "rendered as pictures"; a new word in it is worth reading for such a brand before a release.

A program that can send the user's data somewhere needs a privacy policy (policy 1.5.1). On 31 December 2026 the
moderator asked for one on #475293: BlueEdit can send paragraphs to a cloud model the user chooses and keeps its key.
The policy is <https://blueedit.uk/privacy> (the site's `pages/privacy.html`, written from the code: what is sent,
where and when, the key file, downloads, the site), and `make.py` writes it as `PrivacyUrl`. When the program starts
sending anything new, that page changes with it.

## What was checked, what was not

- `winget validate` (winget 1.29) passes the manifests.
- `tasks installer-sandbox`: the silent install, the entry in Programs and Features (name, publisher, version),
  an install over it, the silent uninstall.
- Not checked here: `winget install --manifest` itself. It needs winget's `LocalManifestFiles` setting, an
  administrator setting of this computer, and a clean Windows in Sandbox has no winget at all ([ci.md](../ci.md)).
  Microsoft's pipeline does that install on the pull request.

## A new version

After a release: `.\tasks.ps1 winget <version>`, then a pull request to microsoft/winget-pkgs with the new folder
(from the fork `loglux/winget-pkgs`). Not yet automatic in `release.yml`; each pull request is reviewed, a version
usually within days.
