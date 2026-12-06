extends RefCounted
## DispensingPresenter — turns the workflow's state into what a panel can draw.
##
## Why this file exists
## --------------------
## The workflow owns sequence: it refuses steps out of order and records what
## happened. It does not own *commentary*, and when the panel started asking it for
## step purposes and required-field lists, the workflow passed the project's
## twenty-public-method limit. The lint rule was right — the class was doing two
## jobs. So the split is: the workflow knows what is *legal*, this knows what is
## *legible*, and neither decides the other's business.
##
## The three-valued display rule
## -----------------------------
## `not_checked` is presented as loudly as `fail`. An unreviewed interaction check
## is not a clean bill of health, and a UI that renders "could not check" in the same
## colour as "checked, fine" is the specific failure mode this phase exists to
## prevent. Every function here that summarises findings keeps the three states
## separate all the way to the pixel.
##
## No Godot binary exists in this build environment; nothing here has been run.

## Severity -> (heading, colour). `not_checked` sits between pass and fail on
## purpose: it is not a verdict, and it is not nothing.
const SEVERITY_STYLE := {
	"ok": {"title": "CHECKED", "colour": Color(0.42, 0.73, 0.48)},
	"not_applicable": {"title": "NOT APPLICABLE", "colour": Color(0.55, 0.58, 0.62)},
	"not_checked": {"title": "NOT CHECKED", "colour": Color(0.86, 0.68, 0.30)},
	"fail": {"title": "FAILED", "colour": Color(0.86, 0.36, 0.34)},
}

const OUTCOME_TITLES := {
	"proceed": "Proceed",
	"request_clarification": "Ask the prescriber to clarify",
	"contact_prescriber": "Contact the prescriber",
	"alternative_pathway": "Recommend an alternative pathway",
	"refer": "Refer",
	"decline": "Decline to supply",
}

## Why each step exists, in a sentence. Separate from the workflow's STEPS so the
## sequence stays a pure order and this stays commentary a reviewer can argue with.
const STEP_PURPOSE := {
	"DS-01": "Someone is at the counter and needs something.",
	"DS-02": "Establish what was actually asked for, in the patient's own words.",
	"DS-03": "Know which medicine or service is in play before judging it.",
	"DS-04": "Find out who this is, what they take, and what they react to.",
	"DS-05": "Test the request on its own terms before touching a pack.",
	"DS-06": "Find out whether there is anything to supply, and whether it is in date.",
	"DS-07": "Run the clinical and legal checks the case needs.",
	"DS-08": "Decide, and be able to say why.",
	"DS-09": "Choose the specific pack that will be supplied.",
	"DS-10": "Agree the amount and the directions that will be printed.",
	"DS-11": "Produce a label from the confirmed fields, distinct from a prescription.",
	"DS-12": "Check the pack in hand against the label before it leaves.",
	"DS-13": "Say what this patient needs to hear about this medicine.",
	"DS-14": "Hand it over, with the label on it.",
	"DS-15": "Take the stock out of the ledger, in the ledger's own terms.",
	"DS-16": "Leave a record that the encounter happened.",
}

## What each step needs before it can run. The workflow performs the step but
## cannot invent a quantity or a patient's name, so the panel has to ask for these;
## naming them here keeps the list in one place instead of rediscovered per scene.
const STEP_INPUTS := {
	"DS-02": {"fields": ["words"], "why": "the request as the patient said it"},
	"DS-03": {"fields": ["service"], "why": "which medicine or service is wanted"},
	"DS-04": {"fields": ["facts"], "why": "what the history-taking established"},
	"DS-05": {"fields": [], "why": "the assessment runs on what was received"},
	"DS-06": {"fields": [], "why": "availability is read from the ledger"},
	"DS-07": {"fields": [], "why": "the checks run on the assessment"},
	"DS-08": {"fields": ["outcome", "reason"], "why": "the decision, and why"},
	"DS-09": {"fields": ["medicine_id"], "why": "which pack is being supplied"},
	"DS-10": {"fields": ["quantity", "unit", "directions"],
		"why": "the amount, and how to take it"},
	"DS-11": {"fields": ["label"], "why": "the label fields"},
	"DS-12": {"fields": ["medicine", "strength", "quantity", "patient"],
		"why": "what was physically checked against the pack"},
	"DS-13": {"fields": ["points"], "why": "what was said in counselling"},
	"DS-14": {"fields": ["quantity", "medicine_id"], "why": "what was handed over"},
	"DS-15": {"fields": ["movement"], "why": "the stock movement"},
	"DS-16": {"fields": ["reference"], "why": "the transaction reference"},
}


## The step sequence plus where the student is in it. Reads the workflow's own
## tables rather than a copy, so a step added there appears here.
static func steps(wf: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var done: Array = wf.get("completed")
	var current := str(wf.get("current"))
	var steps_table: Array = wf.get("STEPS")
	var index_now := -1
	for i in steps_table.size():
		if str(steps_table[i]["id"]) == current:
			index_now = i
	for i in steps_table.size():
		var step: Dictionary = steps_table[i]
		var state := "upcoming"
		if done.has(str(step["id"])):
			state = "done"
		elif i == index_now:
			state = "current"
		out.append({
			"id": str(step["id"]),
			"wf": str(step["wf"]),
			"title": str(step["label"]),
			"purpose": str(STEP_PURPOSE.get(str(step["id"]), "")),
			"state": state,
		})
	return out


## The counts behind the header line. Returned as data because the panel colours
## each number differently, and a pre-formatted string would lose that.
static func finding_counts(assessment: Dictionary) -> Dictionary:
	var counts := {"ok": 0, "fail": 0, "not_checked": 0, "not_applicable": 0}
	for f in assessment.get("findings", []):
		var sev := str(f.get("severity", "fail"))
		if not counts.has(sev):
			sev = "fail"
		counts[sev] = int(counts[sev]) + 1
	return counts


static func evidence_line(assessment: Dictionary) -> String:
	var c := finding_counts(assessment)
	var line := ("%d established · %d failed · %d could not be checked · "
		+ "%d not applicable") % [c["ok"], c["fail"], c["not_checked"],
			c["not_applicable"]]
	if int(c["not_checked"]) > 0:
		line += "  —  the gaps are part of the result, not a clean bill of health"
	return line


## Findings grouped for display, keeping the four states in a stable order so the
## panel does not reshuffle between refreshes.
static func grouped_findings(assessment: Dictionary) -> Array[Dictionary]:
	var order := ["fail", "not_checked", "ok", "not_applicable"]
	var out: Array[Dictionary] = []
	for sev in order:
		for f in assessment.get("findings", []):
			var s := str(f.get("severity", "fail"))
			if s != sev:
				continue
			var style: Dictionary = SEVERITY_STYLE.get(sev, SEVERITY_STYLE["fail"])
			out.append({
				"severity": sev,
				"heading": str(style["title"]),
				"colour": style["colour"],
				"title": str(f.get("title", f.get("check_id", ""))),
				"detail": str(f.get("detail", "")),
				"basis": str(f.get("basis", "")),
				"citation": str(f.get("citation", "")),
				"rule_id": str(f.get("rule_id", "")),
			})
	return out


## What the next step needs. Empty fields plus a 'why' means the step runs from
## state the workflow already holds.
static func next_requirement(wf: Node) -> Dictionary:
	var current := str(wf.get("current"))
	var base: Dictionary = STEP_INPUTS.get(current, {"fields": [], "why": ""})
	return {
		"step": current,
		"label": str(wf.call("step_label", current)),
		"fields": base["fields"],
		"why": base["why"],
	}


## The label as printed, or an explicit message. `{}` from the workflow means no
## label has been prepared; a blank form would be read as one that had.
static func label_lines(wf: Node) -> PackedStringArray:
	var lab: Dictionary = wf.get("label")
	if lab.is_empty():
		return PackedStringArray([
			"No label yet.",
			"",
			"A label is prepared at DS-11, after the quantity and directions are",
			"confirmed. It is not prepared before the medicine is selected, because",
			"a label for an unselected medicine is a guess with a date on it.",
		])
	return wf.call("render_label", lab)


static func audit_lines(wf: Node) -> PackedStringArray:
	var out := PackedStringArray()
	var entries: Array = wf.get("entries")
	for e in entries:
		var line := "%03d  %-11s %s" % [int(e.get("seq", 0)),
			str(e.get("action", "")), str(e.get("detail", ""))]
		out.append(line)
	if out.is_empty():
		out.append("Nothing recorded yet.")
	return out


## The outcome vocabulary, for the debrief. A student who stopped early should be
## able to see the branch they did not take.
static func outcome_title(outcome: String) -> String:
	return str(OUTCOME_TITLES.get(outcome, outcome))
