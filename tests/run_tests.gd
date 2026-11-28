extends SceneTree

# ── TestCtx — assertion helper passed to each suite ──────────────
class TestCtx:
	var passed := 0
	var failed := 0
	var total := 0
	var failures: Array = []
	var current_suite: String = ""
	var verbose: bool = true

	func suite(name: String):
		current_suite = name
		if verbose:
			print("\n[Suite %s]" % name)

	func _record(ok: bool, msg: String):
		total += 1
		if ok:
			passed += 1
			if verbose:
				print("  PASS: %s" % msg)
		else:
			failed += 1
			failures.append("[%s] %s" % [current_suite, msg])
			print("  FAIL: %s" % msg)

	func assert_eq(a, b, msg: String = ""):
		var detail = msg if msg != "" else "%s == %s" % [str(a), str(b)]
		_record(a == b, "%s  (got %s expected %s)" % [detail, str(a), str(b)] if a != b else detail)

	func assert_neq(a, b, msg: String = ""):
		var detail = msg if msg != "" else "%s != %s" % [str(a), str(b)]
		_record(a != b, detail)

	func assert_true(v, msg: String = ""):
		var detail = msg if msg != "" else "true"
		_record(bool(v) == true, detail)

	func assert_false(v, msg: String = ""):
		var detail = msg if msg != "" else "false"
		_record(bool(v) == false, detail)

	func assert_approx(a: float, b: float, eps: float = 0.001, msg: String = ""):
		var detail = msg if msg != "" else "approx %s ~ %s" % [str(a), str(b)]
		_record(abs(a - b) <= eps, "%s  (delta %.6f eps %.4f)" % [detail, abs(a-b), eps] if abs(a-b) > eps else detail)

	func assert_gt(a, b, msg: String = ""):
		var detail = msg if msg != "" else "%s > %s" % [str(a), str(b)]
		_record(a > b, detail)

	func assert_gte(a, b, msg: String = ""):
		_record(a >= b, msg if msg != "" else "%s >= %s" % [str(a), str(b)])

	func assert_lt(a, b, msg: String = ""):
		_record(a < b, msg if msg != "" else "%s < %s" % [str(a), str(b)])

	func assert_between(v: float, lo: float, hi: float, msg: String = ""):
		var detail = msg if msg != "" else "%s in [%.2f, %.2f]" % [str(v), lo, hi]
		_record(v >= lo and v <= hi, detail)

	func assert_not_null(v, msg: String = ""):
		_record(v != null, msg if msg != "" else "not null")

# ── Runner ───────────────────────────────────────────────────────
var SUITES := [
	"res://tests/test_game_state.gd",
	"res://tests/test_player_math.gd",
	"res://tests/test_enemy.gd",
	"res://tests/test_enemy_v2.gd",
	"res://tests/test_world.gd",
	"res://tests/test_shrine.gd",
	"res://tests/test_game_version.gd",
	"res://tests/test_visual_fx.gd",
	"res://tests/test_settings_panel.gd",
	"res://tests/test_camera_mode.gd",
	"res://tests/test_weapons_enemies.gd",
	"res://tests/test_loading_and_sky.gd",
	"res://tests/test_slipstream_boss.gd",
	"res://tests/test_armor_pickups.gd",
]

func _init():
	# slight delay so engine prints settle
	print("=== TRIBESLIDE TEST RUNNER ===")
	print("Godot %s | %s" % [Engine.get_version_info().get("string",""), Time.get_datetime_string_from_system()])
	print("Suites: %d" % SUITES.size())
	var ctx = TestCtx.new()
	var overall_passed := 0
	var overall_failed := 0
	var overall_total := 0
	var all_failures: Array = []

	for suite_path in SUITES:
		var res = load(suite_path)
		if res == null:
			print("\n[Suite MISSING: %s]" % suite_path)
			overall_failed += 1
			all_failures.append("[runner] missing suite %s" % suite_path)
			continue
		var inst = res.new()
		if not inst.has_method("run"):
			print("[Suite %s] no run() method — SKIP" % suite_path)
			continue
		# fresh ctx counters per suite but keep cumulative
		var before_total = ctx.total
		var before_failed = ctx.failed
		# call suite
		inst.run(ctx)
		var suite_total = ctx.total - before_total
		var suite_failed = ctx.failed - before_failed
		var suite_passed = suite_total - suite_failed
		print("  -> %s: %d passed / %d total" % [suite_path.get_file(), suite_passed, suite_total])
		overall_passed += suite_passed
		overall_failed += suite_failed
		overall_total += suite_total
	# summary
	print("\n=== SUMMARY ===")
	print("Passed: %d / %d" % [overall_passed, overall_total])
	if overall_failed > 0:
		print("Failed: %d" % overall_failed)
		for f in ctx.failures:
			print("  - %s" % f)
		print("\n[RESULT] FAIL")
		quit(1)
	else:
		print("All tests passed.")
		print("[RESULT] PASS")
		quit(0)
