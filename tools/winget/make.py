"""The winget manifests of a release (docs/tech/winget.md): the three YAML files microsoft/winget-pkgs takes, for
the installer the release already has.

    python tools/winget/make.py 0.4.9            # into publish-winget\manifests\l\Loglux\BlueEdit\0.4.9
    winget validate --manifest publish-winget\manifests\l\Loglux\BlueEdit\0.4.9

The installer's address, SHA-256 and date come from GitHub's release (its assets carry their digests); everything else
is fixed here, so each release's manifests differ only by those.
"""
import argparse
import json
import pathlib
import subprocess

REPO = "loglux/blueedit"
ID = "Loglux.BlueEdit"
SCHEMA = "1.28.0"
ROOT = pathlib.Path(__file__).resolve().parents[2]
# tools/installer/blueedit.iss: AppId, as Programs and Features knows the program (Inno adds _is1)
PRODUCT_CODE = "{6A3F1C2E-8B4D-4E7A-9C51-2F0D7B8E4A13}_is1"

DESCRIPTION = """\
BlueEdit is a console text editor for Markdown notes, LaTeX mathematics and code, in the terminal you already use \
(Windows Terminal, a console, a session over SSH), with menus and F-keys.

- Markdown with a live preview (markup hidden except on the caret's line) and a reading mode; tables aligned, \
images shown as pictures.
- LaTeX formulas as Unicode, display formulas laid out over several rows, or rendered as pictures in Windows Terminal.
- Spelling with the dictionaries Windows has; grammar and style from the checker you choose (LanguageTool, Harper, a \
local or a cloud language model). Typing never waits for them.
- Code: highlighting, completion, errors and definitions from language servers.

The command is `be`. The installer is for the current user, without administrator rights."""


def release(version):
    # gh writes UTF-8; read as the system's code page, the Cyrillic in 0.4.12's notes stopped this (18 December 2026)
    data = json.loads(subprocess.run(["gh", "api", f"repos/{REPO}/releases/tags/v{version}"], capture_output=True,
                                     text=True, encoding="utf-8", check=True).stdout)
    setup = next(a for a in data["assets"] if a["name"] == f"blueedit-{version}-win-x64-setup.exe")
    return setup["browser_download_url"], setup["digest"].removeprefix("sha256:").upper(), data["published_at"][:10]


def head(schema_name):
    return f"# yaml-language-server: $schema=https://aka.ms/winget-manifest.{schema_name}.{SCHEMA}.schema.json\n\n"


def manifests(version, url, sha256, date):
    common = f"PackageIdentifier: {ID}\nPackageVersion: {version}\n"
    yield f"{ID}.yaml", head("version") + common + f"""\
DefaultLocale: en-US
ManifestType: version
ManifestVersion: {SCHEMA}
"""
    yield f"{ID}.installer.yaml", head("installer") + common + f"""\
InstallerType: inno
Scope: user
InstallModes:
- interactive
- silent
- silentWithProgress
UpgradeBehavior: install
Commands:
- be
ProductCode: '{PRODUCT_CODE}'
ReleaseDate: {date}
AppsAndFeaturesEntries:
- DisplayName: BlueEdit
  Publisher: Vladislav Sorokin
  ProductCode: '{PRODUCT_CODE}'
Installers:
- Architecture: x64
  InstallerUrl: {url}
  InstallerSha256: {sha256}
ManifestType: installer
ManifestVersion: {SCHEMA}
"""
    body = "\n".join("  " + line if line else "" for line in DESCRIPTION.splitlines())
    yield f"{ID}.locale.en-US.yaml", head("defaultLocale") + common + f"""\
PackageLocale: en-US
Publisher: Vladislav Sorokin
PublisherUrl: https://github.com/loglux
PublisherSupportUrl: https://github.com/{REPO}/issues
PrivacyUrl: https://blueedit.uk/privacy
Author: Vladislav Sorokin
PackageName: BlueEdit
PackageUrl: https://blueedit.uk
License: MIT
LicenseUrl: https://github.com/{REPO}/blob/main/LICENSE
Copyright: Copyright (c) 2026 Vladislav Sorokin
ShortDescription: A fast console text editor for writing, mathematics and code.
Description: |-
{body}
Moniker: blueedit
Tags:
- console
- editor
- latex
- markdown
- notes
- terminal
- text-editor
- tui
ReleaseNotesUrl: https://github.com/{REPO}/releases/tag/v{version}
Documentations:
- DocumentLabel: README
  DocumentUrl: https://github.com/{REPO}#readme
ManifestType: defaultLocale
ManifestVersion: {SCHEMA}
"""


def main():
    p = argparse.ArgumentParser()
    p.add_argument("version")
    p.add_argument("--out", default=str(ROOT / "publish-winget"))
    version = p.parse_args().version
    out = pathlib.Path(p.parse_args().out) / "manifests" / "l" / "Loglux" / "BlueEdit" / version
    out.mkdir(parents=True, exist_ok=True)
    for name, text in manifests(version, *release(version)):
        (out / name).write_text(text, encoding="utf-8", newline="\n")
    print(out)


if __name__ == "__main__":
    main()
