extends GutHookScript
## Prints the coverage report and fails the run when below target (only when COVERAGE=1).
## COVERAGE_TARGET sets the minimum total line coverage in percent (default 0).
## COVERAGE_FILE, when set, also writes the raw coverage data to that path.

const Coverage = preload("res://addons/coverage/Coverage.gd")


func run() -> void:
	if OS.get_environment("COVERAGE") != "1":
		return
	var coverage = Coverage.get_instance()
	var out_file := OS.get_environment("COVERAGE_FILE")
	if not out_file.is_empty():
		coverage.save_coverage_file(out_file)
	var total_target := OS.get_environment("COVERAGE_TARGET").to_float()
	# The addon compares with a strict ">", so a 0% target still needs a hair below zero.
	# INF disables the per-file check; only the total is enforced.
	coverage.set_coverage_targets(total_target - 0.001, INF)
	coverage.finalize(Coverage.Verbosity.AllFiles)
	if not coverage.coverage_passing():
		gut.get_logger().failed("Line coverage %.1f%% is below the %.1f%% target" % [coverage.coverage_percent(), total_target])
		set_exit_code(2)
