extends RefCounted

# GAME VERSION — single source + Keep a Changelog parser.
# Canonical semver: ProjectSettings "application/config/version"
# Notes file: res://docs/CHANGELOG.md (also shown in Main Menu Patch Notes)

const CHANGELOG_PATH := "res://docs/CHANGELOG.md"
const MAX_MODAL_ENTRIES := 8

static func current() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))


static func load_raw() -> String:
	if not FileAccess.file_exists(CHANGELOG_PATH):
		return ""
	var f := FileAccess.open(CHANGELOG_PATH, FileAccess.READ)
	if f == null:
		return ""
	return f.get_as_text()


static func parse_entries(md: String) -> Array:
	if md == "":
		md = load_raw()
	var cut := md.find("\n## How to log")
	if cut < 0:
		cut = md.find("\n---\n")
	if cut > 0:
		md = md.substr(0, cut)
	var entries: Array = []
	var current := {}
	var section := ""
	for line in md.split("\n"):
		var t: String = line.strip_edges()
		if t.begins_with("## "):
			if not current.is_empty():
				entries.append(current)
			current = _parse_heading(t)
			section = ""
			continue
		if current.is_empty():
			continue
		if t.begins_with("### "):
			section = t.substr(4).strip_edges().to_lower()
			continue
		if t.begins_with("- "):
			var bullet := t.substr(2).strip_edges()
			var key := _section_key(section)
			(current[key] as Array).append(bullet)
			(current["all"] as Array).append(bullet)
	if not current.is_empty():
		entries.append(current)
	return entries


static func latest_released(entries: Array = []) -> String:
	if entries.is_empty():
		entries = parse_entries("")
	for e in entries:
		var v := str(e.get("version", ""))
		if _is_semver(v):
			return v
	return ""


static func player_bbcode(entries: Array = [], max_entries: int = MAX_MODAL_ENTRIES) -> String:
	if entries.is_empty():
		entries = parse_entries("")
	if entries.is_empty():
		return "[i]No changelog found at docs/CHANGELOG.md[/i]"
	var parts: PackedStringArray = []
	var shown := 0
	for e in entries:
		if shown >= max_entries:
			break
		var ver := str(e.get("version", ""))
		if ver == "Unreleased" and (e.get("all", []) as Array).is_empty():
			continue
		shown += 1
		var title := str(e.get("title", "")).strip_edges()
		var date := str(e.get("date", "")).strip_edges()
		var head := ver
		if date != "" and ver != date:
			head += "  ·  " + date
		if title != "":
			head += "  —  " + title
		parts.append("[color=#66ffaa][b]%s[/b][/color]" % head)
		_append_section(parts, "Added", e.get("added", []))
		_append_section(parts, "Changed", e.get("changed", []))
		_append_section(parts, "Fixed", e.get("fixed", []))
		_append_section(parts, "Removed", e.get("removed", []))
		# leftover bullets (legacy "Updated" or unsectioned)
		var leftover: Array = []
		for b in e.get("updated", []):
			leftover.append(b)
		if leftover.size() > 0:
			_append_section(parts, "Updated", leftover)
		parts.append("")
	return "\n".join(parts).strip_edges()


static func _append_section(parts: PackedStringArray, label: String, bullets: Array) -> void:
	if bullets.is_empty():
		return
	parts.append("[color=#8eb4ff]%s[/color]" % label)
	for b in bullets:
		parts.append("• " + str(b))


static func _section_key(section: String) -> String:
	match section:
		"added":
			return "added"
		"changed":
			return "changed"
		"fixed":
			return "fixed"
		"removed":
			return "removed"
		"updated":
			return "updated"
		_:
			return "changed"


static func _is_semver(v: String) -> bool:
	var re := RegEx.new()
	re.compile("^\\d+\\.\\d+\\.\\d+$")
	return re.search(v) != null


static func _parse_heading(t: String) -> Dictionary:
	var d := {
		"version": "",
		"date": "",
		"title": "",
		"added": [],
		"changed": [],
		"fixed": [],
		"removed": [],
		"updated": [],
		"all": [],
	}
	var rest := t.substr(3).strip_edges()
	if rest.begins_with("[Unreleased]") or rest == "Unreleased":
		d.version = "Unreleased"
		return d
	# Keep a Changelog: [0.5.5] - 2026-09-02 — Title
	if rest.begins_with("["):
		var close := rest.find("]")
		if close > 1:
			var ver_maybe := rest.substr(1, close - 1)
			if _is_semver(ver_maybe):
				d.version = ver_maybe
				var after := _lstrip_dashes(rest.substr(close + 1).strip_edges())
				if _looks_like_date(after):
					d.date = after.substr(0, 10)
					d.title = _lstrip_dashes(after.substr(10).strip_edges())
				else:
					d.title = after
				return d
	# Legacy: Unreleased — 2026-09-02 Title (0.5.4)
	if rest.begins_with("Unreleased"):
		var after_u := _lstrip_dashes(rest.substr("Unreleased".length()).strip_edges())
		if _looks_like_date(after_u):
			d.date = after_u.substr(0, 10)
			var mid := _lstrip_dashes(after_u.substr(10).strip_edges())
			var par := mid.rfind("(")
			if par >= 0 and mid.ends_with(")"):
				var inside := mid.substr(par + 1, mid.length() - par - 2)
				if _is_semver(inside):
					d.version = inside
					d.title = mid.substr(0, par).strip_edges()
					return d
			d.title = mid
			return d
	# Date-only: 2026-09-02 — Title
	if _looks_like_date(rest):
		d.date = rest.substr(0, 10)
		d.title = _lstrip_dashes(rest.substr(10).strip_edges())
		return d
	d.title = rest
	return d


static func _looks_like_date(s: String) -> bool:
	if s.length() < 10:
		return false
	return s.substr(4, 1) == "-" and s.substr(7, 1) == "-" and s.substr(0, 4).is_valid_int()


static func _lstrip_dashes(s: String) -> String:
	while s.length() > 0:
		var ch := s.unicode_at(0)
		# space, hyphen, en-dash, em-dash
		if ch == 0x20 or ch == 0x2D or ch == 0x2013 or ch == 0x2014:
			s = s.substr(1).strip_edges()
			continue
		break
	return s.strip_edges()
