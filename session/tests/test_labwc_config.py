#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Checks that the kiosk labwc config still says what the README promises.

Standard library only, like the rest of the Python here. The compositor
itself is checked by hand under nested labwc (launcher/README.md); what
those checks found is in docs/research/kiosk-containment.md.
"""

import pathlib
import subprocess
import unittest
import xml.etree.ElementTree as ET

LABWC_DIR = pathlib.Path(__file__).resolve().parent.parent / "labwc"
CONFIG = LABWC_DIR / "rc.xml"
ENVIRONMENT = LABWC_DIR / "environment"
AUTOSTART = LABWC_DIR / "autostart"

# The action of a binding that is there only to keep a key from the window
# in front (#215). labwc throws away a binding whose only action is None,
# so it needs a real one; this one turns off a setting nothing turns on.
KEEP_FROM_APPS = "DisableScrollWheelEmulation"


def combination(key):
    # labwc reads a binding's modifier letters as written and its key name
    # in any case (keybind.c), so "C-f5" is the same binding as "C-F5".
    *modifiers, name = key.split("-")
    return frozenset(modifiers), name.lower()


def environment():
    # As labwc reads the file (session.c): one name=value a line, the spaces
    # around each trimmed, comments and empty lines skipped, and a later line
    # for the same name winning.
    settings = {}
    for line in ENVIRONMENT.read_text().splitlines():
        line = line.strip()
        if line and not line.startswith("#"):
            name, _, value = line.partition("=")
            settings[name.strip()] = value.strip()
    return settings


class LabwcConfigTest(unittest.TestCase):
    def setUp(self):
        self.root = ET.parse(CONFIG).getroot()

    def test_is_a_labwc_config(self):
        self.assertEqual(self.root.tag, "labwc_config")

    def test_launcher_rule_makes_it_fullscreen_without_decorations(self):
        rules = [
            rule
            for rule in self.root.findall("./windowRules/windowRule")
            if rule.get("identifier") == "cairn-launcher"
        ]
        self.assertEqual(len(rules), 1, "exactly one rule for the launcher")
        rule = rules[0]
        self.assertEqual(rule.get("serverDecoration"), "no")
        actions = [action.get("name") for action in rule.findall("action")]
        self.assertIn("ToggleFullscreen", actions)

    def test_default_keybinds_are_turned_off(self):
        # labwc loads its defaults when a config has no keybind at all.
        keybinds = self.root.findall("./keyboard/keybind")
        self.assertTrue(keybinds, "at least one keybind, or the defaults load")
        self.assertIsNone(self.root.find("./keyboard/default"))

    def test_default_mousebinds_are_turned_off(self):
        mousebinds = self.root.findall("./mouse/context/mousebind")
        self.assertTrue(mousebinds, "at least one mousebind, or the defaults load")
        self.assertIsNone(self.root.find("./mouse/default"))

    def test_every_window_is_undecorated_and_cannot_ask_for_focus(self):
        # X11 windows got a titlebar and an activation request took focus
        # from the launcher until this rule existed (kiosk-containment.md).
        rules = self.root.findall("./windowRules/windowRule")
        catch_all = [rule for rule in rules if rule.get("identifier") == "*"]
        self.assertEqual(len(catch_all), 1, "exactly one rule for every window")
        rule = catch_all[0]
        self.assertEqual(rule.get("serverDecoration"), "no")
        self.assertEqual(rule.get("ignoreFocusRequest"), "yes")
        # Later rules win in labwc, so the catch-all must come first.
        self.assertIs(rules[0], rule)

    def test_steam_windows_are_iconified_but_still_reported(self):
        # The sign-in window came up centred over the grown-up screen until
        # this rule existed (steam-containment.md). labwc matches the
        # WM_CLASS instance, so "steamwebhelper" is the one that hides the
        # client's windows; "steam" covers the bootstrapper.
        rules = self.root.findall("./windowRules/windowRule")
        by_id = {rule.get("identifier"): rule for rule in rules}
        for identifier in ("steamwebhelper", "steam"):
            rule = by_id.get(identifier)
            self.assertIsNotNone(rule, f"a rule for {identifier}")
            actions = [action.get("name") for action in rule.findall("action")]
            self.assertEqual(actions, ["Iconify"])
            # Dropping the foreign-toplevel handle would blind the launcher.
            self.assertIsNone(rule.get("skipTaskbar"))
            # The catch-all comes first, so these must come after it.
            self.assertGreater(rules.index(rule), rules.index(by_id["*"]))

    def test_scummvm_windows_are_maximized_not_toggled(self):
        # A ScummVM game whose launch entry loses its config opened as a
        # small window over the launcher (2026-10-27). ToggleFullscreen
        # would undo the games that asked for fullscreen themselves.
        rules = self.root.findall("./windowRules/windowRule")
        by_id = {rule.get("identifier"): rule for rule in rules}
        rule = by_id.get("scummvm")
        self.assertIsNotNone(rule, "a rule for scummvm")
        actions = [(a.get("name"), a.get("direction")) for a in rule.findall("action")]
        self.assertEqual(actions, [("Maximize", "both")])
        self.assertGreater(rules.index(rule), rules.index(by_id["*"]))

    def test_the_grown_up_combination_runs_the_give_up_helper(self):
        # ADR-0018: Ctrl-Alt-Home runs cairn-give-up, which ends a stuck app.
        keybinds = {k.get("key"): k for k in self.root.findall("./keyboard/keybind")}
        bind = keybinds.get("C-A-Home")
        self.assertIsNotNone(bind, "a C-A-Home keybind")
        commands = [a.get("command") for a in bind.findall("./action[@name='Execute']")]
        self.assertEqual(commands, ["cairn-give-up"])

    def test_the_leave_key_politely_closes_the_window_in_front(self):
        # ADR-0019: Super+Q is the child's way out of any app. Close, not
        # Kill: the app gets to ask about unsaved work, and the launcher
        # gets to turn the request into one step back.
        keybinds = {k.get("key"): k for k in self.root.findall("./keyboard/keybind")}
        bind = keybinds.get("W-q")
        self.assertIsNotNone(bind, "a W-q keybind")
        actions = [a.get("name") for a in bind.findall("action")]
        self.assertEqual(actions, ["Close"])
        # A held key would repeat the close 25 times a second.
        self.assertEqual(bind.get("onRelease"), "yes")

    def test_only_the_ways_out_and_the_volume_keys_are_bound(self):
        # ADR-0018 and ADR-0019: Ctrl-Alt-Home for a grown-up, Super+Q for
        # the child; and a laptop's volume keys (#43). Every other binding,
        # Super alone included, does nothing, and a key kept from the apps
        # (below) does nothing on purpose.
        active = {
            k.get("key")
            for k in self.root.findall("./keyboard/keybind")
            if any(a.get("name") not in ("None", KEEP_FROM_APPS) for a in k.findall("action"))
        }
        self.assertEqual(
            active,
            {"C-A-Home", "W-q", "XF86_AudioRaiseVolume", "XF86_AudioLowerVolume", "XF86_AudioMute"},
        )

    def test_scummvms_menu_key_is_kept_from_games(self):
        # #215: Ctrl+F5 opened ScummVM's own menu over a game, and its
        # Return to Launcher led to ScummVM's game manager. labwc keeps a
        # key it has a binding for from the window in front, so a binding
        # that does nothing keeps the menu shut. It is the only kept key.
        keybinds = self.root.findall("./keyboard/keybind")
        kept = [
            k for k in keybinds if [a.get("name") for a in k.findall("action")] == [KEEP_FROM_APPS]
        ]
        self.assertEqual([k.get("key") for k in kept], ["C-F5"])
        # labwc keeps only the last binding for a key, so a second one,
        # None included, would hand Ctrl+F5 back to the games.
        combinations = [combination(k.get("key")) for k in keybinds]
        self.assertEqual(combinations.count(combination("C-F5")), 1)
        # On release, labwc keeps back whichever key comes up first, so a
        # game could miss Ctrl being let go.
        self.assertIn(kept[0].get("onRelease"), (None, "no"))

    def test_kept_keys_change_nothing_and_no_window_can_take_them(self):
        # A kept key turns off scroll-wheel emulation, so it does nothing
        # only while nothing turns that on. ToggleKeybinds is the one way
        # labwc 0.9.6 lets a window have the keys the kiosk binds; it
        # offers no protocol for a program to ask for them
        # (kiosk-containment.md). labwc ignores the case of action names.
        names = {action.get("name", "").lower() for action in self.root.iter("action")}
        for name in ("EnableScrollWheelEmulation", "ToggleScrollWheelEmulation", "ToggleKeybinds"):
            self.assertNotIn(name.lower(), names)

    def test_volume_keys_run_the_volume_helper(self):
        # #171, ADR-0064: up turns a muted speaker back on, then steps up,
        # so each key runs one program, by name (#244). What the helper
        # asks of wpctl is checked in test_volume.py.
        keybinds = {k.get("key"): k for k in self.root.findall("./keyboard/keybind")}
        expected = {
            "XF86_AudioRaiseVolume": "cairn-volume up",
            "XF86_AudioLowerVolume": "cairn-volume down",
            "XF86_AudioMute": "cairn-volume mute",
        }
        for key, command in expected.items():
            with self.subTest(key=key):
                bind = keybinds.get(key)
                self.assertIsNotNone(bind, f"a {key} keybind")
                actions = [(a.get("name"), a.get("command")) for a in bind.findall("action")]
                self.assertEqual(actions, [("Execute", command)])

    def test_a_held_mute_key_toggles_once_and_a_held_volume_key_steps_on(self):
        # labwc repeats a held binding 25 times a second. A held Mute would
        # turn the sound off and on over and over; on release it acts once.
        # Up and Down repeat, as a volume key does anywhere else.
        keybinds = {k.get("key"): k for k in self.root.findall("./keyboard/keybind")}
        self.assertEqual(keybinds["XF86_AudioMute"].get("onRelease"), "yes")
        for key in ("XF86_AudioRaiseVolume", "XF86_AudioLowerVolume"):
            with self.subTest(key=key):
                self.assertIn(keybinds[key].get("onRelease"), (None, "no"))

    def test_the_power_button_is_a_tap_to_ignore_and_a_hold_to_power_off(self):
        # ADR-0018, in logind's hands rather than the compositor's.
        conf = (LABWC_DIR.parent / "logind.conf.d" / "10-cairn-power.conf").read_text()
        settings = {}
        for line in conf.splitlines():
            line = line.strip()
            if line and not line.startswith(("#", "[")):
                name, _, value = line.partition("=")
                settings[name] = value
        self.assertEqual(settings.get("HandlePowerKey"), "ignore")
        self.assertEqual(settings.get("HandlePowerKeyLongPress"), "poweroff")
        # No program's shutdown lock stops the hold (ADR-0049); logind's
        # default would let any session's program refuse it.
        self.assertEqual(settings.get("PowerKeyIgnoreInhibited"), "yes")
        # No power-button binding in the kiosk either, so a tap is nothing.
        keys = [k.get("key") for k in self.root.findall("./keyboard/keybind")]
        self.assertNotIn("XF86PowerOff", keys)

    def test_vt_switching_keysyms_are_removed_from_the_keymap(self):
        # labwc switches VTs on XF86Switch_VT keysyms in code, with no rc.xml
        # option; the XKB option takes the keysyms out of the keymap instead.
        options = environment().get("XKB_DEFAULT_OPTIONS", "").split(",")
        self.assertIn("srvrkeys:none", options)

    def test_the_kiosk_finds_its_programs_only_in_the_systems_folders(self):
        # #244: the keys above run cairn-give-up and cairn-volume by name. labwc
        # finds them and the launcher through its own PATH, and the launcher
        # finds the programs it runs by name through the same one. The login's
        # PATH begins with two folders in the child's own home, where a
        # program could take the place of one of Cairn's. labwc sets this PATH
        # before it starts anything, and the programs it starts keep it.
        self.assertEqual(environment().get("PATH"), "/usr/local/bin:/usr/bin:/bin")

    def test_the_kiosk_starts_the_volume_bar_and_nothing_else(self):
        # ADR-0064: labwc runs this file with sh just after the launcher.
        # The bar is named, found through the kiosk's PATH (#244), and runs
        # in the background, so the file ends at once.
        text = AUTOSTART.read_text()
        self.assertTrue(text.startswith("# SPDX-License-Identifier: Apache-2.0\n"))
        commands = [line for line in text.splitlines() if line.strip() and not line.startswith("#")]
        self.assertEqual(commands, ["cairn-volume-bar &"])
        subprocess.run(["sh", "-n", str(AUTOSTART)], check=True)

    def test_nothing_runs_when_the_kiosk_ends(self):
        # labwc runs a file called shutdown in this folder as it ends; the
        # bar ends with the session on its own, and nothing else needs to
        # run then.
        self.assertFalse((LABWC_DIR / "shutdown").exists())

    def test_no_other_file_can_replace_the_kiosks_environment(self):
        # After the file, labwc reads each *.env file in an environment.d
        # folder beside it (session.c). A line there would replace one in the
        # file, the PATH and the XKB option included. Cairn installs only the
        # file, and a nested labwc started with this folder should read only
        # the file too.
        self.assertFalse((LABWC_DIR / "environment.d").exists())


if __name__ == "__main__":
    unittest.main()
