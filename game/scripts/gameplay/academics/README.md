# College Academic Life Simulation

Modular academic simulation under `game/scripts/gameplay/academics/`:

- `config/academic_calendar.gd` — wraps Domain `WorldClock` with holidays and non-class weekdays.
- `timetable/academic_timetable_runtime.gd` — validates Domain `Subject`/`TimetableSlot` schedules, detects overlaps, tracks statuses.
- `classes/class_session_runtime.gd` — enforces classroom match, minimum participation duration, and late thresholds.
- `attendance/attendance_manager.gd` — aggregates Domain `AttendanceRecord` with per-session deduplication.
- `grading/grading_profile.gd` — configurable grade boundaries and deterministic GPA via Domain `GpaCalculator`. Sample BD 5.0 profile is fictional demo data.
- `examinations/exam_runtime.gd` — schedules exams, validates marks, prevents duplicate result submissions.
- `runtime/academic_progression.gd` — tracks course completion and semester GPA history.
- `demo/` — fictional offline playable demo (`game/scenes/gameplay/demo/first_academic_day_demo.tscn`).

## Running Demo & Tests

```bash
godot --path game res://scenes/gameplay/demo/first_academic_day_demo.tscn
godot --headless --path game -s res://tests/gameplay/academics/run_academics_sim_tests.gd
```
