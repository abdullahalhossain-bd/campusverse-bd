# Dialogue Runtime

Reusable data-only Dialogue Runtime under `game/scripts/gameplay/dialogue/`.

- `dialogue_condition.gd` — safe data-only quest/objective conditions.
- `dialogue_action.gd` — controlled actions (`OFFER_QUEST`, `ACCEPT_QUEST`, `ADVANCE_OBJECTIVE`, `END_CONVERSATION`).
- `dialogue_graph_validator.gd` — checks node references and detects cycles via DFS.
- `dialogue_runtime.gd` — manages conversation state, conditional options, actions, and loop protection.

Reuses Domain `DialogueNode` and `DialogueOption`. Never executes arbitrary GDScript or downloaded code.
