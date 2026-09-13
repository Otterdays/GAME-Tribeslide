extends RefCounted

func run(ctx):
	var GV = load("res://scripts/game_version.gd")

	ctx.suite("GameVersion: canonical semver")
	var ver = str(GV.current())
	ctx.assert_true(ver != "", "current() nonempty")
	var re_semver = RegEx.new()
	re_semver.compile("^\\d+\\.\\d+\\.\\d+$")
	ctx.assert_true(re_semver.search(ver) != null, "current() is MAJOR.MINOR.PATCH got %s" % ver)
	ctx.assert_eq(ver, str(ProjectSettings.get_setting("application/config/version", "")), "current() == project.godot config/version")

	ctx.suite("GameVersion: changelog file")
	ctx.assert_true(FileAccess.file_exists("res://docs/CHANGELOG.md"), "docs/CHANGELOG.md exists")
	var raw = GV.load_raw()
	ctx.assert_true(raw.length() > 80, "changelog has content")
	ctx.assert_true(raw.contains("Keep a Changelog") or raw.contains("Added"), "changelog Keep a Changelog-ish")

	ctx.suite("GameVersion: parser fixture")
	var fixture = """# Changelog
## [Unreleased]

## [9.8.7] - 2026-09-02 — Fixture Title
### Added
- new thing
### Fixed
- old bug
## Unreleased — 2026-09-01 Legacy Title (1.2.3)
### Changed
- legacy bullet
## 2026-09-01 — Ancient notes
- proto
---
## How to log
- ignore me
"""
	var entries = GV.parse_entries(fixture)
	ctx.assert_true(entries.size() >= 3, "fixture parsed >=3 entries got %d" % entries.size())
	ctx.assert_eq(str(entries[0].get("version", "")), "Unreleased", "first is Unreleased")
	ctx.assert_eq(str(entries[1].get("version", "")), "9.8.7", "KAC version")
	ctx.assert_eq(str(entries[1].get("date", "")), "2026-09-02", "KAC date")
	ctx.assert_eq(str(entries[1].get("title", "")), "Fixture Title", "KAC title")
	ctx.assert_eq((entries[1].get("added", []) as Array).size(), 1, "KAC added count")
	ctx.assert_eq((entries[1].get("fixed", []) as Array).size(), 1, "KAC fixed count")
	ctx.assert_eq(str(entries[2].get("version", "")), "1.2.3", "legacy Unreleased (ver) parsed")
	ctx.assert_eq(GV.latest_released(entries), "9.8.7", "latest_released skips empty Unreleased")
	var bb = GV.player_bbcode(entries, 4)
	ctx.assert_true(bb.contains("9.8.7"), "bbcode includes version")
	ctx.assert_true(bb.contains("new thing"), "bbcode includes added bullet")
	ctx.assert_false(bb.contains("ignore me"), "How to log not in modal")

	ctx.suite("GameVersion: live changelog matches project version")
	var live = GV.parse_entries("")
	ctx.assert_true(live.size() >= 1, "live changelog has entries")
	var latest = GV.latest_released(live)
	ctx.assert_eq(latest, ver, "latest CHANGELOG semver == application/config/version (bump both)")
	var live_bb = GV.player_bbcode(live, 8)
	ctx.assert_true(live_bb.contains(ver), "modal bbcode mentions current version")

	ctx.suite("GameVersion: docs headers mention version")
	_assert_file_contains(ctx, "res://README.md", ver, "README.md")
	_assert_file_contains(ctx, "res://AGENTS.md", ver, "AGENTS.md")
	_assert_file_contains(ctx, "res://docs/CHANGELOG.md", "[" + ver + "]", "CHANGELOG heading ## [X.Y.Z]")

	ctx.suite("GameVersion: menu does not hardcode stale version")
	var menu_src = FileAccess.get_file_as_string("res://scripts/main_menu.gd")
	ctx.assert_false(menu_src.contains("v0.4"), "main_menu.gd must not hardcode v0.4")
	ctx.assert_true(menu_src.contains("game_version.gd"), "main_menu.gd loads game_version.gd")
	ctx.assert_true(menu_src.contains("BtnChangelog"), "main_menu.gd names BtnChangelog")
	ctx.assert_true(menu_src.contains("ChangelogPanel"), "main_menu.gd has ChangelogPanel")

	ctx.suite("GameVersion: changelog panel instantiates")
	var panel_script = load("res://scripts/changelog_panel.gd")
	ctx.assert_not_null(panel_script, "changelog_panel.gd loads")
	var panel = panel_script.new()
	ctx.assert_not_null(panel, "changelog_panel.new()")
	ctx.assert_true(panel is Panel, "is Panel")
	panel.free()


func _assert_file_contains(ctx, path: String, needle: String, label: String):
	ctx.assert_true(FileAccess.file_exists(path), "%s exists" % label)
	var txt = FileAccess.get_file_as_string(path)
	ctx.assert_true(txt.contains(needle), "%s contains '%s'" % [label, needle])
