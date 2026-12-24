# Quest Runtime & Playable Demo

Reusable Quest Runtime under `game/scripts/gameplay/quests/` plus the mandatory **First Day at College** playable demo under `game/scripts/gameplay/demo/` and `game/scenes/gameplay/demo/first_day_demo.tscn`.

- `quest_event.gd` — typed event model (`NPC_INTERACTED`, `DIALOGUE_NODE_COMPLETED`, `LOCATION_REACHED`, `OBJECTIVE_CONDITION_MET`).
- `quest_event_bus.gd` — non-global event dispatcher with `event_id` deduplication.
- `quest_runtime_coordinator.gd` — manages offer/accept/decline/objective/completion, delegating persistence/rewards to `CompleteQuestUseCase` when configured.

## Running the Demo

Open `game/scenes/gameplay/demo/first_day_demo.tscn` in Godot 4.8 or run:

```bash
godot --path game res://scenes/gameplay/demo/first_day_demo.tscn
```

## Running Tests

```bash
godot --headless --path game -s res://tests/gameplay/dialogue/run_dialogue_quest_tests.gd
```
