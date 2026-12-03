"""Train experimental rival policies in the real Godot combat scene."""

import argparse
from collections import deque
import json
from pathlib import Path
import subprocess
import tempfile

import numpy as np


ROOT = Path(__file__).resolve().parents[2]
RIVALS = {"varkai": b"V", "tazume": b"T", "nazuri": b"N", "odrak": b"O", "zairen": b"Z"}
VERSION, INPUTS, ACTIONS = 1, 13, 9
LIGHT, HEAVY, SIGNATURE = 4, 5, 6
HIDDEN = 32
BATCH_SIZE = 32


class Arena:
    def __init__(self, godot):
        self.godot = godot

    def __enter__(self):
        self.temp = tempfile.TemporaryDirectory(prefix="khairo-brisket-")
        log = str(Path(self.temp.name) / "godot.log")
        try:
            self.process = subprocess.Popen(
                [self.godot, "--headless", "--fixed-fps", "60", "--path", str(ROOT),
                 "--log-file", log, "--script", "res://tools/brisket_arena.gd"],
                stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            )
            hello = self._read()
            if hello.get("version") != VERSION or not hello.get("ready"):
                raise RuntimeError("Versão do protocolo de combate incompatível.")
        except BaseException:
            if hasattr(self, "process"):
                self.__exit__(None, None, None)
            else:
                self.temp.cleanup()
            raise
        return self

    def __exit__(self, *_error):
        try:
            if self.process.poll() is None:
                self.process.communicate(input=b"q", timeout=5)
        except subprocess.TimeoutExpired:
            self.process.kill()
            self.process.communicate()
        finally:
            self.process.stdin.close()
            self.process.stdout.close()
            self.temp.cleanup()

    def _read(self):
        recent = deque(maxlen=8)
        for raw in iter(self.process.stdout.readline, b""):
            line = raw.decode("utf-8", errors="replace").strip()
            if line.startswith("BRISKET "):
                response = json.loads(line.removeprefix("BRISKET "))
                if "error" in response:
                    raise RuntimeError(response["error"])
                return response
            if line:
                recent.append(line)
        raise RuntimeError("O Godot encerrou a arena de treino.\n" + "\n".join(recent))

    def request(self, command):
        self.process.stdin.write(command)
        self.process.stdin.flush()
        return self._read()


class Policy:
    def __init__(self, rng):
        self.rng = rng
        self.w1 = rng.normal(0, np.sqrt(2 / INPUTS), (HIDDEN, INPUTS)).astype(np.float32)
        self.b1 = np.zeros(HIDDEN, dtype=np.float32)
        self.w2 = rng.normal(0, 0.04, (ACTIONS, HIDDEN)).astype(np.float32)
        self.b2 = np.zeros(ACTIONS, dtype=np.float32)
        self.sync_target()
        self.memory = deque(maxlen=8000)
        self.updates = 0

    def sync_target(self):
        self.target = tuple(value.copy() for value in (self.w1, self.b1, self.w2, self.b2))

    def choose(self, state, epsilon, guidance=0.0):
        legal = state["legal_actions"]
        if self.rng.random() < epsilon:
            hint = state.get("rule_action")
            if hint in legal and self.rng.random() < guidance:
                return hint
            return int(self.rng.choice(legal))
        features = np.asarray(state["observation"], dtype=np.float32)
        hidden = np.maximum(0, self.w1 @ features + self.b1)
        scores = self.w2 @ hidden + self.b2
        return legal[int(np.argmax(scores[legal]))]

    def learn(self, state, action, reward, following):
        self.memory.append((state["observation"], action, reward, following))
        if len(self.memory) < BATCH_SIZE:
            return
        indexes = self.rng.choice(len(self.memory), size=BATCH_SIZE, replace=False)
        states, actions, rewards, next_states = zip(*(self.memory[index] for index in indexes))
        inputs = np.asarray(states, dtype=np.float32)
        next_inputs = np.asarray([item["observation"] for item in next_states], dtype=np.float32)
        legal = np.zeros((BATCH_SIZE, ACTIONS), dtype=bool)
        for index, item in enumerate(next_states):
            legal[index, item["legal_actions"]] = True
        w1, b1, w2, b2 = self.target
        target_scores = np.maximum(0, next_inputs @ w1.T + b1) @ w2.T + b2
        next_values = np.where(legal, target_scores, -np.inf).max(axis=1)
        ongoing = np.asarray([not item["done"] for item in next_states], dtype=np.float32)
        target_values = np.asarray(rewards, dtype=np.float32) + 0.97 * ongoing * next_values

        hidden = np.maximum(0, inputs @ self.w1.T + self.b1)
        values = hidden @ self.w2.T + self.b2
        rows = np.arange(BATCH_SIZE)
        delta = np.zeros_like(values)
        delta[rows, actions] = np.clip(values[rows, actions] - target_values, -1, 1) / BATCH_SIZE
        hidden_delta = (delta @ self.w2) * (hidden > 0)
        rate = 0.003
        self.w2 -= rate * (delta.T @ hidden)
        self.b2 -= rate * delta.sum(axis=0)
        self.w1 -= rate * (hidden_delta.T @ inputs)
        self.b1 -= rate * hidden_delta.sum(axis=0)
        self.updates += 1
        if self.updates % 100 == 0:
            self.sync_target()

    def export(self, path):
        def packed(*arrays):
            return ", ".join(format(float(value), ".8g") for array in arrays for value in array.flat)

        path.write_text(
            '[gd_resource type="Resource" script_class="RivalPolicy" format=3]\n\n'
            '[ext_resource type="Script" path="res://scripts/data/RivalPolicy.gd" id="1"]\n\n'
            '[resource]\n'
            'script = ExtResource("1")\n'
            f'contract_version = {VERSION}\n'
            f'layers = PackedInt32Array({INPUTS}, {HIDDEN}, {ACTIONS})\n'
            f'weights = PackedFloat32Array({packed(self.w1, self.w2)})\n'
            f'biases = PackedFloat32Array({packed(self.b1, self.b2)})\n',
            encoding="utf-8",
        )


class StyleDiscriminator:
    def __init__(self, count):
        self.weights = np.zeros((count, 7 + ACTIONS), dtype=np.float32)

    def observe(self, state, action, style):
        observation = state["observation"]
        features = np.zeros(self.weights.shape[1], dtype=np.float32)
        features[:7] = [observation[index] for index in (0, 1, 2, 7, 8, 9, 10)]
        features[7 + action] = 1
        logits = self.weights @ features
        logits -= logits.max()
        probabilities = np.exp(logits)
        probabilities /= probabilities.sum()
        reward = float(np.log(max(probabilities[style] * len(probabilities), 1e-4)))
        probabilities[style] -= 1
        self.weights -= 0.015 * np.outer(probabilities, features)
        return float(np.clip(reward, -1.5, 1.5))


def signature_bonus(name, state, action, damage):
    distance, rival_velocity, *_ = state["observation"]
    opening = state["observation"][8]
    matches = {
        "varkai": action in (LIGHT, HEAVY),
        "tazume": action in (HEAVY, SIGNATURE) and distance >= 0.085,
        "nazuri": action == HEAVY and distance <= 0.09 and (rival_velocity < -0.02 or opening > 0.9),
        "odrak": action == HEAVY and distance <= 0.09,
        "zairen": action in (LIGHT, HEAVY) and opening > 0.9,
    }
    return min(0.12, damage) if matches[name] else 0.0


def run_training(arena, names, policies, budget, diversity=False):
    discriminator = StyleDiscriminator(len(names)) if diversity else None
    steps = [0] * len(names)
    while min(steps) < budget:
        for index, (name, policy) in enumerate(zip(names, policies)):
            if steps[index] >= budget:
                continue
            reset = RIVALS[name].lower() if diversity else RIVALS[name]
            state = arena.request(reset)
            while steps[index] < budget and not state["done"]:
                epsilon = max(0.08, 0.70 * (1 - steps[index] / budget))
                guidance = 0.0 if diversity else 0.65
                action = policy.choose(state, epsilon, guidance)
                following = arena.request(str(action).encode("ascii"))
                dealt, taken = following["damage_dealt"], following["damage_taken"]
                if discriminator is not None:
                    reward = 0.20 * discriminator.observe(state, action, index) + 0.30 * (dealt - taken)
                else:
                    reward = (
                        2.0 * following["outcome"] + dealt - 0.8 * taken - 0.002
                        + signature_bonus(name, state, action, dealt)
                    )
                policy.learn(state, action, reward, following)
                state = following
                steps[index] += 1


def evaluate(arena, name, policy, episodes):
    results = {-1: 0, 0: 0, 1: 0}
    attacks = np.zeros(ACTIONS, dtype=int)
    for _ in range(episodes):
        state = arena.request(RIVALS[name])
        while not state["done"]:
            action = policy.choose(state, 0.0)
            attacks[action] += 1
            state = arena.request(str(action).encode("ascii"))
        results[state["outcome"]] += 1
    return {
        "wins": results[1], "losses": results[-1], "timeouts": results[0],
        "action_counts": attacks.tolist(), "updates": policy.updates,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, help="Godot executable. Use the console executable on Windows.")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--rivals", nargs="+", choices=RIVALS, default=list(RIVALS))
    parser.add_argument("--diversity-steps", type=int, default=5000, help="Training decisions per rival.")
    parser.add_argument("--tune-steps", type=int, default=12000, help="Training decisions per rival.")
    parser.add_argument("--eval-episodes", type=int, default=4)
    parser.add_argument("--seed", type=int, default=17, help="Seed for the trainer's NumPy generator.")
    args = parser.parse_args()
    if len(set(args.rivals)) != len(args.rivals) or min(args.diversity_steps, args.tune_steps, args.eval_episodes) < 0:
        parser.error("Escolha rivais distintos e números de passos não negativos.")
    if args.diversity_steps and len(args.rivals) < 2:
        parser.error("Treine pelo menos dois rivais para medir diversidade.")
    if args.diversity_steps + args.tune_steps < BATCH_SIZE:
        parser.error(f"Use pelo menos {BATCH_SIZE} decisões de treino.")

    rng = np.random.default_rng(args.seed)
    policies = [Policy(rng) for _ in args.rivals]
    args.output.mkdir(parents=True, exist_ok=True)
    with Arena(args.godot) as arena:
        run_training(arena, args.rivals, policies, args.diversity_steps, diversity=True)
        print("Diversidade concluída.", flush=True)
        for policy in policies:
            policy.memory.clear()
            policy.sync_target()
        run_training(arena, args.rivals, policies, args.tune_steps)
        print("Ajuste por rival concluído.", flush=True)
        metrics = {}
        for name, policy in zip(args.rivals, policies):
            metrics[name] = evaluate(arena, name, policy, args.eval_episodes)
            policy.export(args.output / f"{name}_policy.tres")
            print(name, metrics[name], flush=True)
        (args.output / "evaluation.json").write_text(json.dumps(metrics, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
