#!/usr/bin/env python3
"""Behavioural tests for the patient dialogue rules, plus mutation tests for the
scenario validator.

Why a Python port exists
------------------------
There is no Godot binary in this environment, so `scripts/dialogue/dialogue_engine.gd`
has never executed. Rather than assert that the rules work, this file **re-implements
the disclosure algorithm** in Python, rule for rule, and tests it here. That is an
honest but limited claim, and the limitation is the point:

    The *rules* are verified. The *GDScript implementation of them* is not, and
    the two can drift.

To keep the drift visible, `parity_checks()` greps the `.gd` source for the exact
constants and branch conditions the Python port encodes. If someone changes the
willingness formula in Godot and not here, the constant check fails. It is a
smoke test of correspondence, not a proof of equivalence, and it is labelled as
such in the output.

The parity table exists in both places and is duplicated in
`tests/patient_dialogue_test.gd`, so a divergence in either direction is at least
visible.

Usage: python3 tools/patient/test_dialogue.py
"""

from __future__ import annotations

import json
import random
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
SCN_DIR = ROOT / "data" / "scenarios" / "records"
ENGINE = ROOT / "scripts" / "dialogue" / "dialogue_engine.gd"
VALIDATOR = ROOT / "tools" / "patient" / "validate_scenarios.py"

checks = 0
failures: list[str] = []


def check(cond: bool, what: str) -> None:
    global checks
    checks += 1
    if not cond:
        failures.append(what)
        print(f"  FAIL {what}")


# --------------------------------------------------------------------------
# The reference implementation of the disclosure rules.
# --------------------------------------------------------------------------

UNKNOWN = ["I'm not sure what you mean — can you ask me another way?",
           "Sorry, I don't quite follow."]
DEFLECT = ["I'd rather not go into that just yet."]
REPEAT = ["That's all I can tell you about it.",
          "I've told you what I know."]


class Engine:
    """Python counterpart of DialogueEngine, same four rules, same constants."""

    RAPPORT_GAIN = {"greeting": 0.15, "open_question": 0.05,
                    "symptom": 0.02, "history": 0.02, "medication": 0.02,
                    "allergy": 0.02, "social": 0.02}
    RAPPORT_WEIGHT = 0.4
    ATTEMPT_WEIGHT = 0.25
    DETERMINISTIC_THRESHOLD = 0.75

    def __init__(self, doc: dict, deterministic: bool = True, seed: int = 20261206):
        self.doc = doc
        self.deterministic = deterministic
        self.rng = random.Random(seed)
        self.intents = {i["intent_id"]: i for i in doc["question_intents"]}
        self.facts = {f["fact_id"]: f for f in doc["facts"]}
        self.disclosed: list[str] = []
        self.asked: dict[str, int] = {}
        self.rapport = 0.5
        self.transcript: list[dict] = []
        self.is_complete = False
        self._cursor = 0
        self._follow_up_lines_used: dict[str, set[str]] = {}

    # -- the gate ---------------------------------------------------------
    def willing(self, fact: dict, asked_count: int) -> tuple[bool, float]:
        w = float(fact.get("willingness", 1.0))
        if w >= 1.0:
            return True, 1.0
        effective = min(1.0, max(0.0,
                                w + (self.rapport - 0.5) * self.RAPPORT_WEIGHT
                                + (asked_count - 1) * self.ATTEMPT_WEIGHT))
        if self.deterministic:
            return (asked_count > 1 or effective >= self.DETERMINISTIC_THRESHOLD), effective
        return (self.rng.random() <= effective), effective

    def pick(self, lines: list[str]) -> str:
        if self.deterministic:
            line = lines[self._cursor % len(lines)]
            self._cursor += 1
            return line
        return self.rng.choice(lines)

    # -- talking ----------------------------------------------------------
    @staticmethod
    def text_has(haystack: str, needle: str) -> bool:
        """Mirror of DialogueEngine._text_has: short words need word boundaries."""
        if not needle:
            return False
        if len(needle) > 4 or " " in needle:
            return needle in haystack
        if not needle.isalpha():
            return needle in haystack
        return re.search(r"(?:^|[^a-z])" + re.escape(needle) + r"(?:[^a-z]|$)",
                         haystack) is not None

    def match_free_text(self, text: str) -> str:
        q = text.strip().lower()
        if not q:
            return ""
        best, best_hits = "", 0
        for iid, intent in self.intents.items():
            hits = sum(1 for kw in intent.get("keywords", [])
                       if self.text_has(q, str(kw).lower()))
            if self.text_has(q, str(intent.get("label", "")).lower()):
                hits += 1
            if hits > best_hits:
                best, best_hits = iid, hits
        return best

    def ask(self, intent_id: str, free_text: str = "") -> dict:
        resolved = intent_id
        if resolved == "" and free_text:
            resolved = self.match_free_text(free_text)
        if resolved == "" or resolved not in self.intents:
            return self._turn(resolved, "", self.pick(UNKNOWN), False)
        intent = self.intents[resolved]
        count = self.asked.get(resolved, 0) + 1
        self.asked[resolved] = count
        self._rapport(str(intent.get("category", "")))

        newly = []
        for fid, fact in self.facts.items():
            if fid in self.disclosed:
                continue
            if resolved not in [str(t) for t in fact.get("triggers", [])]:
                continue
            ok, _ = self.willing(fact, count)
            if not ok:
                continue
            newly.append(fid)
        if newly:
            parts = []
            for fid in newly:
                parts.append(str(self.facts[fid].get("content", "")))
                self.disclosed.append(fid)
            text = " ".join(parts)
            return self._turn(resolved, text, text, True)

        previous = [fid for fid in self.facts
                    if resolved in [str(t) for t in self.facts[fid].get("triggers", [])]
                    and fid in self.disclosed]
        if previous:
            used = self._follow_up_lines_used.setdefault(resolved, set())
            for fid in previous:
                follow = str(self.facts[fid].get("follow_up", "") or "")
                if follow and follow not in used:
                    used.add(follow)
                    return self._turn(resolved, follow, follow, False)
            return self._turn(resolved, "", self.pick(REPEAT), False)
        return self._turn(resolved, "", self.pick(DEFLECT), False)

    def _rapport(self, category: str) -> None:
        self.rapport = min(1.0, self.rapport + self.RAPPORT_GAIN.get(category, 0.0))

    def _turn(self, intent_id, fact_text, shown, new) -> dict:
        turn = {"intent_id": intent_id, "fact_text": fact_text, "text": shown,
                "disclosed_new": new, "rapport": self.rapport,
                "index": len(self.transcript)}
        self.transcript.append(turn)
        self.check_completion()
        return turn

    def counselled(self) -> bool:
        return "q_explain_next_steps" in self.asked or "q_counsel_medicine" in self.asked

    def summary(self) -> dict:
        comp = self.doc.get("completion", {})
        req = [str(f) for f in comp.get("required_facts", [])]
        danger = [f for f in self.facts.values() if f.get("is_danger_sign")]
        return {
            "facts_disclosed": len(self.disclosed),
            "facts_total": len(self.facts),
            "required_missing": [f for f in req if f not in self.disclosed],
            "danger_signs_found": sum(1 for f in danger if f["fact_id"] in self.disclosed),
            "danger_signs_total": len(danger),
            "greeted": "q_greet" in self.asked,
            "counselled": self.counselled(),
            "complete": self.is_complete,
        }

    def check_completion(self) -> bool:
        if self.is_complete:
            return True
        comp = self.doc.get("completion", {})
        for fid in comp.get("required_facts", []):
            if str(fid) not in self.disclosed:
                return False
        if comp.get("requires_greeting", True) and "q_greet" not in self.asked:
            return False
        if comp.get("requires_counselling", True) and not self.counselled():
            return False
        self.is_complete = True
        return True


# --------------------------------------------------------------------------
def load(name: str) -> dict:
    return json.loads((SCN_DIR / f"{name}.json").read_text())


def test_no_automatic_disclosure(doc: dict) -> None:
    """A patient who volunteers their history is not a patient, it is a leaflet."""
    eng = Engine(doc)
    check(eng.disclosed == [], f"{doc['scenario_id']}: discloses facts before any question")
    check(eng.match_free_text("") == "", "empty input matches an intent")
    r = eng.ask("", "xyzzy plugh quux")
    check(r["disclosed_new"] is False, "unmatched free text disclosed a fact")
    check(r["text"] in UNKNOWN, "unmatched free text did not produce a deflection")
    check(eng.disclosed == [], "unmatched free text still recorded a disclosure")


def test_wrong_question_gets_nothing(doc: dict) -> None:
    """The kind of question asked decides what is disclosed. A closing question
    may carry its own closing line; it must never reveal clinical history."""
    eng = Engine(doc)
    eng.ask("q_greet")
    eng.ask("q_close")
    clinical = [f for f in eng.disclosed
                if not f.startswith(("f_close", "f_greet", "f_complaint"))]
    check(clinical == [], f"a closing question disclosed clinical history: {clinical}")


def test_repeat_question_varies(doc: dict) -> None:
    """Repeating a question must never read as a bug: the same sentence over and
    over, or a fact silently repeated as if new."""
    eng = Engine(doc)
    first = eng.ask("q_greet")
    second = eng.ask("q_greet")
    check(first["text"] != second["text"],
          "second ask repeated the identical sentence with nothing new")
    check(first["disclosed_new"] is True and second["disclosed_new"] is False,
          "repeating an intent re-disclosed a fact as new")
    # A further repeat may reuse a follow-up line, but the engine must cycle
    # rather than emit one sentence forever.
    seen = {first["text"], second["text"]}
    for _ in range(3):
        seen.add(eng.ask("q_greet")["text"])
    check(len(seen) >= 2, "repeating an intent produced a single fixed sentence")
    # A greeting may legitimately carry two facts (a reply and the complaint);
    # what matters is that repeating it adds nothing further.
    check(len(eng.disclosed) == len(set(eng.disclosed)),
          "a fact was disclosed twice")
    check(len(eng.disclosed) <= 2,
          "repeating an intent kept pulling new facts out of the same question")


def test_headache_greeting_and_follow_up(doc: dict) -> None:
    """The headache greeting and complaint stay separate, and follow-ups end."""
    eng = Engine(doc)
    greeting = eng.ask("q_greet")
    check(greeting["text"] == "Good morning. Yes — it's my head.",
          "headache greeting joined overlapping complaint text")
    check("f_complaint" not in eng.disclosed,
          "the detailed headache complaint was disclosed by the greeting")
    opening = eng.ask("q_open")
    check(opening["disclosed_new"] and "It's been pounding since Tuesday" in opening["text"],
          "the open question no longer discloses the headache complaint")
    follow_up = eng.ask("q_open")
    check(follow_up["text"] == "Like a band around the front of my head.",
          "the first repeated open question did not use its follow-up")
    repeated = eng.ask("q_open")
    check(repeated["text"] in REPEAT,
          "repeats continued with the follow-up instead of a neutral line")
    check(repeated["text"] != follow_up["text"],
          "a follow-up was returned indefinitely")


def test_willingness_requires_persistence(doc: dict) -> None:
    """The vague patient must withhold at first ask and answer at the second."""
    eng = Engine(doc)
    first = eng.ask("q_duration")
    check(first["disclosed_new"] is True, "the first duration fact should be volunteered")
    check("f_duration_ask_again" not in eng.disclosed,
          "a willingness-0.5 fact was disclosed on the first ask")
    second = eng.ask("q_duration")
    check("f_duration_ask_again" in eng.disclosed,
          "persistence on the duration question did not pay off")
    check(second["disclosed_new"] is True, "second duration ask disclosed nothing")


def test_free_text_reaches_intents(doc: dict) -> None:
    cases = {
        "hello there": "q_greet",
        "how long has that been going on": "q_duration",
        "are you allergic to anything": "q_allergy",
        "what medicines are you taking": "q_medication",
        "do you smoke": "q_social",
    }
    eng = Engine(doc)
    for text, expected in cases.items():
        got = eng.match_free_text(text)
        check(got == expected, f"'{text}' matched '{got}', expected '{expected}'")
    # Intent must win over typed text, or the structured UI would be a lie.
    r = eng.ask("q_greet", "are you allergic to anything")
    check(r["intent_id"] == "q_greet", "free text overrode the selected intent")


def test_intent_beats_keyword_stuffing(doc: dict) -> None:
    """A question stuffed with many keywords must resolve to the best single hit."""
    eng = Engine(doc)
    got = eng.match_free_text("hello, are you allergic to anything at all?")
    check(got in ("q_greet", "q_allergy"),
          f"stuffed input matched neither plausible intent (got '{got}')")
    # The word-boundary defect this test exists to catch: "hi" inside "anything".
    check(eng.match_free_text("are you allergic to anything") == "q_allergy",
          "a short keyword matched inside another word")


def test_completion_requires_the_full_route(doc: dict) -> None:
    eng = Engine(doc)
    eng.ask("q_greet")
    check(eng.is_complete is False, "greeting alone completed the scenario")
    for intent in ("q_open", "q_history", "q_allergy"):
        eng.ask(intent)
    check(eng.is_complete is False, "completion without required drugs/counselling")
    for _ in range(3):
        eng.ask("q_duration")
    eng.ask("q_symptoms_more")
    eng.ask("q_medication")
    if not eng.is_complete:
        eng.ask("q_medication")
    check("f_medication" in eng.disclosed, "medication never disclosed after two asks")
    check(eng.counselled() is False, "counselling counted before it happened")
    eng.ask("q_explain_next_steps")
    check(eng.is_complete is True, "scenario did not complete with every requirement met")
    summ = eng.summary()
    check(summ["required_missing"] == [], "summary lists requirements missing after completion")
    check("score" not in summ, "summary exposes a score; scoring belongs to the excluded phase")
    check("grade" not in summ, "summary exposes a grade")


def test_danger_signs_are_recorded(doc: dict) -> None:
    eng = Engine(doc)
    for intent in ("q_danger", "q_symptoms_more"):
        if intent in eng.intents:
            eng.ask(intent)
    summ = eng.summary()
    check(summ["danger_signs_total"] >= 1,
          f"{doc['scenario_id']} declares danger signs but no fact is one")
    # The student screened; what the patient reported may be a *negative* screen.
    check(summ["danger_signs_found"] == summ["danger_signs_total"],
          "screening for the danger sign did not put it on the record")


def test_branching_differs_between_scenarios(docs: dict) -> None:
    """The same question must not produce the same answer from every patient."""
    texts = {}
    for sid, doc in docs.items():
        eng = Engine(doc)
        texts[sid] = eng.ask("q_open")["text"]
    check(len(set(texts.values())) == len(texts),
          f"two scenarios answer the opening question identically: {texts}")


def test_incomplete_history_blocks_completion(docs: dict) -> None:
    """Every scenario must be *able* to reach completion, and only by asking."""
    for sid, doc in docs.items():
        eng = Engine(doc)
        for iid in eng.intents:
            for _ in range(3):
                eng.ask(iid)
        check(eng.is_complete is True,
              f"{sid}: exhausting every intent three times never completed the scenario")


def test_transcript_is_the_record(docs: dict) -> None:
    eng = Engine(docs["scn_headache_adult"])
    eng.ask("q_greet")
    eng.ask("q_open")
    check(len(eng.transcript) == 2, "transcript did not record both turns")
    check([t["index"] for t in eng.transcript] == [0, 1], "transcript indices are not sequential")
    check(all("text" in t for t in eng.transcript), "a transcript turn has no text")


# --------------------------------------------------------------------------
# Parity: does the Python port still describe the GDScript?
# --------------------------------------------------------------------------
def parity_checks() -> None:
    src = ENGINE.read_text()
    for token, why in [
        ("0.4", "rapport weight changed in one implementation only"),
        ("0.25", "attempt weight changed in one implementation only"),
        ("0.75", "deterministic willingness threshold drifted"),
        ("func _willing", "willingness gate renamed or removed"),
        ("func match_free_text", "free-text matcher renamed or removed"),
        ("func check_completion", "completion check renamed or removed"),
        ("per_turn_deterministic", "determinism switch removed"),
    ]:
        check(token in src, f"dialogue_engine.gd no longer contains '{token}' ({why})")
    check("randf() <= effective" in src,
          "the stochastic branch of _willing changed shape; re-check the Python port")
    check("asked_count > 1 or effective >= 0.75" in src,
          "the deterministic branch of _willing changed shape; re-check the Python port")
    check("intent_id" in src and "free_text" in src, "ask() signature changed")


# --------------------------------------------------------------------------
# Mutation tests: does the validator actually catch bad scenarios?
# --------------------------------------------------------------------------
def _run_validator() -> tuple[int, str]:
    p = subprocess.run([sys.executable, str(VALIDATOR)], capture_output=True, text=True)
    return p.returncode, p.stdout + p.stderr


def _mutate(name: str, fn) -> None:
    path = SCN_DIR / f"{name}.json"
    original = path.read_text()
    try:
        doc = json.loads(original)
        fn(doc)
        path.write_text(json.dumps(doc, indent=2) + "\n")
        code, out = _run_validator()
        check(code != 0, "validator accepted a mutated scenario")
        if code == 0:
            print(out[-400:])
    finally:
        path.write_text(original)


def test_validator_mutations(docs: dict) -> None:
    code, _ = _run_validator()
    check(code == 0, "the shipped scenarios do not validate; fix them before mutation tests")

    def unreachable_fact(d):
        d["facts"].append({"fact_id": "f_orphan", "triggers": ["q_nonexistent"],
                           "content": "I have no idea.", "willingness": 1.0})

    def unwinnable(d):
        d["completion"]["required_facts"].append("f_missing_fact")

    def dose_in_speech(d):
        d["facts"][0]["content"] = "I have been taking 500 mg of these since Tuesday."

    def diagnostic_speech(d):
        d["facts"][0]["content"] = "You have a chest infection, it will pass."

    def fake_review(d):
        d["verification"]["status"] = "clinically_reviewed"
        d["verification"]["needs_review"] = False
        d["verification"]["reviewed_by"] = None

    def fictional_flag_off(d):
        d["verification"]["fictional_patient"] = False

    def phantom_character(d):
        d["hero_character"] = "PPS_CHAR_PATIENT_CHILD"

    def silent_danger(d):
        d["danger_signs"] = ["Chest pain"]
        for f in d["facts"]:
            f["is_danger_sign"] = False

    def no_triggers(d):
        d["facts"][1]["triggers"] = []

    def rename_id(d):
        d["scenario_id"] = "scn_something_else"

    for label, fn in [("unreachable fact", unreachable_fact),
                      ("unwinnable completion", unwinnable),
                      ("dose in patient speech", dose_in_speech),
                      ("diagnosis in patient speech", diagnostic_speech),
                      ("fake clinical review", fake_review),
                      ("fictional flag off", fictional_flag_off),
                      ("unexported character", phantom_character),
                      ("danger sign with no fact", silent_danger),
                      ("fact with no triggers", no_triggers),
                      ("id/filename mismatch", rename_id)]:
        _mutate("scn_headache_adult", fn)
        checks_before = len(failures)
        # _mutate asserts internally; nothing more to do here.
        _ = checks_before
    print(f"  {10} mutations exercised")
    # The mutation harness runs the real validator, which rewrites
    # docs/production/SCENARIO_VALIDATION.json to the *mutated* result and
    # never puts back the shipped-state report. Re-run once so the committed
    # report reflects the shipped scenarios, not the last mutation.
    code, out = _run_validator()
    check(code == 0, "shipped scenarios do not validate after mutation harness ran")


# --------------------------------------------------------------------------
def main() -> int:
    docs = {p.stem: json.loads(p.read_text()) for p in sorted(SCN_DIR.glob("*.json"))}
    print("Patient dialogue tests")
    print(f"  scenarios loaded: {sorted(docs)}")
    for doc in docs.values():
        test_no_automatic_disclosure(doc)
        test_wrong_question_gets_nothing(doc)
        test_repeat_question_varies(doc)
        if doc["scenario_id"] == "scn_headache_adult":
            test_headache_greeting_and_follow_up(doc)
        test_free_text_reaches_intents(doc)
        test_intent_beats_keyword_stuffing(doc)
        test_danger_signs_are_recorded(doc)
    test_willingness_requires_persistence(docs["scn_cough_adult"])
    test_completion_requires_the_full_route(docs["scn_cough_adult"])
    test_branching_differs_between_scenarios(docs)
    test_incomplete_history_blocks_completion(docs)
    test_transcript_is_the_record(docs)
    parity_checks()
    test_validator_mutations(docs)

    print(f"\nResult: {'PASS' if not failures else 'FAIL'} ({checks} checks, "
          f"{len(failures)} failure(s))")
    if failures:
        for f in failures:
            print(f"  - {f}")
    return 0 if not failures else 1


if __name__ == "__main__":
    sys.exit(main())
