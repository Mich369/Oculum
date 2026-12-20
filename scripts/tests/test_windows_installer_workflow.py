"""Offline checks for the normal installer wiring, including historical builds."""
from pathlib import Path
import re
import unittest


WORKFLOWS = Path(__file__).resolve().parents[2] / ".github/workflows"
BUILD = (WORKFLOWS / "build_distribution.yml").read_text(encoding="utf-8")
PUBLISH = (WORKFLOWS / "public_downloads.yml").read_text(encoding="utf-8")


class WindowsInstallerWorkflowTests(unittest.TestCase):
    def test_only_the_normal_archive_carries_the_standalone_installer(self):
        windows = BUILD.split("\n  build-windows:\n", 1)[1].split("\n  package-windows-folders:\n", 1)[0]
        self.assertIn("& ./scripts/windows_setup/test.ps1", windows)
        self.assertIn("& ./scripts/windows_setup/build.ps1 -PcDirectory build/distribution", windows)
        archive = windows.split("- name: Upload Windows artifact", 1)[1]
        self.assertIn("name: Oculum-Windows\n", archive)
        self.assertCountEqual(
            re.findall(r"^ +build/distribution/(\S+)$", archive, re.MULTILINE),
            ["Oculum-Windows.zip", "Oculum-Setup.exe", "Oculum-Aggiorna.exe"],
        )
        self.assertEqual(BUILD.count("build/distribution/Oculum-Aggiorna.exe"), 1)
        restore = BUILD.split("- name: Restore unpacked Windows folders", 1)[1].split("- name: Bootstrap normal", 1)[0]
        self.assertIn("build/downloads/windows/Oculum-Aggiorna.exe", restore)
        self.assertIn("Expand-Archive -LiteralPath $normalArchive", restore)
        self.assertNotIn("Oculum-Test-Windows", BUILD)

    def test_publication_detects_installer_support_only_on_the_gated_source(self):
        for workflow in (BUILD, PUBLISH):
            self.assertIn("test_windows_installer*.py", workflow)
        gate = PUBLISH.index("oculum_release_gate.py publication")
        mirror = PUBLISH.index("- name: Mirror verified artifacts")
        self.assertLess(gate, mirror)
        step = PUBLISH[mirror:]
        self.assertIn("SOURCE_SHA: ${{ steps.source.outputs.sha }}", step)
        self.assertIn("SOURCE_RUN_ID: ${{ steps.source.outputs.run_id }}", step)
        self.assertIn("contents/.github/workflows/build_distribution.yml?ref=$SOURCE_SHA", step)
        self.assertIn("options=(--incremental-windows)", step)
        self.assertIn(r"build/distribution/Oculum-Aggiorna\.exe", step)
        self.assertEqual(PUBLISH.count("--windows-installer"), 1)
        self.assertLess(step.index("options+=(--windows-installer)"),
                        step.index('python scripts/publish_github_downloads.py "$SOURCE_RUN_ID" "${options[@]}"'))

