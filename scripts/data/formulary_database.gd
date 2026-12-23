class_name FormularyDatabase
extends RefCounted
## Educational reference data for the PPS formulary overlay.
## This is a deliberately small, extensible dataset, not a prescribing system.

const _DRUGS := [
	{
		"id": "amoxicillin",
		"generic_name": "Amoxicillin",
		"brand_names": ["Amoxil", "Trimox"],
		"drug_class": "Aminopenicillin antibiotic",
		"category": "ANTIBIOTICS",
		"dosage_forms": ["250 mg Capsule", "500 mg Capsule", "500 mg Tablet", "875 mg Tablet", "125 mg/5 mL Oral Suspension"],
		"standard_adult_dose": "500 mg every 8 hours or 875 mg every 12 hours; regimen depends on indication.",
		"max_daily_dose": "Up to 4 g/day in selected indications; adjust for renal function.",
		"contraindications": ["Serious immediate hypersensitivity to amoxicillin or other beta-lactams.", "Review previous severe cutaneous reactions before use."],
		"common_side_effects": ["Diarrhoea", "Nausea", "Rash"],
		"counseling_points": ["Take exactly as prescribed and complete the prescribed course.", "Shake oral suspension and follow its storage instructions.", "Seek urgent help for facial swelling, breathing difficulty, or a severe rash."],
		"interactions": {
			"warfarin": {"severity": "MODERATE", "summary": "Antibiotic treatment may change anticoagulant response and INR in some patients.", "recommendation": "Arrange INR monitoring when clinically appropriate; do not change warfarin without the anticoagulation prescriber."},
			"methotrexate": {"severity": "MODERATE", "summary": "Penicillins may reduce renal clearance of methotrexate and increase toxicity risk.", "recommendation": "Check the methotrexate regimen and monitor for toxicity; seek specialist advice for high-dose therapy."}
		}
	},
	{
		"id": "lisinopril",
		"generic_name": "Lisinopril",
		"brand_names": ["Zestril", "Prinivil"],
		"drug_class": "ACE inhibitor",
		"category": "CARDIOVASCULAR",
		"dosage_forms": ["2.5 mg Tablet", "5 mg Tablet", "10 mg Tablet", "20 mg Tablet", "40 mg Tablet"],
		"standard_adult_dose": "Usually start at 5–10 mg once daily for hypertension; individualize to indication and response.",
		"max_daily_dose": "80 mg/day is the labeled maximum for some indications; doses above 40 mg/day often add little effect.",
		"contraindications": ["Previous ACE-inhibitor-associated angioedema or hereditary/idiopathic angioedema.", "Pregnancy; avoid use and arrange a safer alternative.", "Do not combine with aliskiren in patients with diabetes."],
		"common_side_effects": ["Dry cough", "Dizziness", "Low blood pressure", "Raised potassium"],
		"counseling_points": ["Report facial, lip, or tongue swelling urgently.", "Avoid potassium supplements or potassium salt substitutes unless advised.", "Blood pressure, kidney function, and potassium may need monitoring."],
		"interactions": {
			"ibuprofen": {"severity": "MODERATE", "summary": "NSAIDs can reduce blood-pressure response and may worsen kidney function, especially with dehydration or kidney disease.", "recommendation": "Prefer an appropriate alternative when possible; if combined, use the lowest effective NSAID dose briefly and monitor blood pressure and renal function."}
		}
	},
	{
		"id": "metformin",
		"generic_name": "Metformin",
		"brand_names": ["Glucophage", "Fortamet"],
		"drug_class": "Biguanide antihyperglycaemic",
		"category": "ENDOCRINE",
		"dosage_forms": ["500 mg Tablet", "850 mg Tablet", "1,000 mg Tablet", "500 mg Extended-release Tablet", "750 mg Extended-release Tablet"],
		"standard_adult_dose": "Often start at 500 mg once or twice daily with meals and titrate gradually; formulation and renal function matter.",
		"max_daily_dose": "Product-dependent: commonly 2,000 mg/day extended-release or up to 2,550 mg/day immediate-release.",
		"contraindications": ["Severe renal impairment (eGFR below 30 mL/min/1.73 m²).", "Acute or chronic metabolic acidosis, including diabetic ketoacidosis.", "Temporarily reassess during severe dehydration, hypoxia, sepsis, or selected contrast procedures."],
		"common_side_effects": ["Diarrhoea", "Nausea", "Abdominal discomfort", "Reduced vitamin B12 with long-term use"],
		"counseling_points": ["Take with food and increase the dose only as directed.", "Ask what to do during serious illness or before an imaging procedure with contrast.", "Report unusual weakness, breathing difficulty, or persistent vomiting promptly."],
		"interactions": {
			"ibuprofen": {"severity": "MODERATE", "summary": "NSAID-related kidney injury can reduce metformin clearance and increase accumulation risk.", "recommendation": "Check renal risk and hydration; reassess metformin during acute kidney injury or severe illness."}
		}
	},
	{
		"id": "atorvastatin",
		"generic_name": "Atorvastatin",
		"brand_names": ["Lipitor", "Atorva"],
		"drug_class": "HMG-CoA reductase inhibitor (statin)",
		"category": "CARDIOVASCULAR",
		"dosage_forms": ["10 mg Tablet", "20 mg Tablet", "40 mg Tablet", "80 mg Tablet"],
		"standard_adult_dose": "10–20 mg once daily is a common starting range; select intensity for the indication and patient.",
		"max_daily_dose": "80 mg once daily.",
		"contraindications": ["Active liver disease or unexplained persistent transaminase elevation.", "Pregnancy; review promptly if pregnancy occurs.", "Hypersensitivity to atorvastatin or product components."],
		"common_side_effects": ["Muscle aches", "Headache", "Nausea", "Raised liver enzymes"],
		"counseling_points": ["Take once daily at a consistent time; food is optional.", "Report unexplained muscle pain, tenderness, or weakness, especially with fever or dark urine.", "Continue diet and activity measures; keep follow-up laboratory appointments."],
		"interactions": {
			"azithromycin": {"severity": "MODERATE", "summary": "Macrolide treatment can rarely add to statin-associated muscle injury risk; azithromycin has less CYP3A4 inhibition than some other macrolides.", "recommendation": "Review additional risk factors and counsel about muscle symptoms; consider temporary interruption only on prescriber advice."}
		}
	},
	{
		"id": "warfarin",
		"generic_name": "Warfarin Sodium",
		"brand_names": ["Coumadin", "Jantoven"],
		"drug_class": "Anticoagulant (Vitamin K antagonist)",
		"category": "CARDIOVASCULAR",
		"dosage_forms": ["1 mg Tablet", "2 mg Tablet", "2.5 mg Tablet", "3 mg Tablet", "4 mg Tablet", "5 mg Tablet", "7.5 mg Tablet", "10 mg Tablet"],
		"standard_adult_dose": "Individualize to the indication and INR; no fixed standard maintenance dose.",
		"max_daily_dose": "No universal maximum; dose and target INR must be individualized and monitored.",
		"contraindications": ["Active major bleeding or a very high, uncorrected bleeding risk.", "Pregnancy in most indications; specialist exceptions require explicit management.", "Inability to obtain appropriate INR monitoring or safely follow the regimen."],
		"common_side_effects": ["Bleeding", "Bruising", "Nosebleeds", "Nausea"],
		"counseling_points": ["Take at the same time daily and keep every scheduled INR test.", "Keep vitamin K-containing foods reasonably consistent rather than avoiding them entirely.", "Seek urgent help for unusual bleeding, black stools, severe headache, or a significant fall.", "Check with a pharmacist or prescriber before starting or stopping medicines, supplements, or herbal products."],
		"interactions": {
			"ibuprofen": {"severity": "MAJOR", "summary": "NSAIDs add gastrointestinal and other bleeding risk to anticoagulation; bleeding can rise even without a large INR change.", "recommendation": "Avoid routine co-use. Ask the anticoagulation prescriber for a safer analgesic plan and urgent advice if bleeding occurs."},
			"azithromycin": {"severity": "MAJOR", "summary": "Azithromycin may increase anticoagulant effect or bleeding risk; infection itself can also destabilize INR.", "recommendation": "Contact the anticoagulation service for an individualized INR-monitoring plan and counsel on bleeding signs."},
			"omeprazole": {"severity": "MODERATE", "summary": "Omeprazole may alter warfarin response in some patients.", "recommendation": "Check for a recent start or stop and arrange INR follow-up as appropriate; do not adjust warfarin independently."}
		}
	},
	{
		"id": "ibuprofen",
		"generic_name": "Ibuprofen",
		"brand_names": ["Advil", "Nurofen", "Motrin"],
		"drug_class": "Non-steroidal anti-inflammatory drug (NSAID)",
		"category": "ANALGESICS",
		"dosage_forms": ["200 mg Tablet", "400 mg Tablet", "600 mg Tablet", "800 mg Tablet", "100 mg/5 mL Oral Suspension"],
		"standard_adult_dose": "For short-term OTC use, 200–400 mg every 4–6 hours with food as needed; follow the local product label.",
		"max_daily_dose": "OTC self-care is commonly limited to 1,200 mg/day; prescribed regimens may differ and require supervision.",
		"contraindications": ["Previous severe reaction to ibuprofen, aspirin, or another NSAID.", "Active peptic ulcer or gastrointestinal bleeding.", "Severe renal impairment or significant dehydration.", "Avoid in the third trimester of pregnancy."],
		"common_side_effects": ["Indigestion", "Nausea", "Abdominal pain", "Fluid retention"],
		"counseling_points": ["Use the lowest effective dose for the shortest time and take with food if it upsets the stomach.", "Do not combine with another NSAID unless specifically directed.", "Ask before use with anticoagulants, kidney disease, ulcers, heart failure, or pregnancy."],
		"interactions": {
			"warfarin": {"severity": "MAJOR", "summary": "NSAIDs add gastrointestinal and other bleeding risk to anticoagulation; bleeding can rise even without a large INR change.", "recommendation": "Avoid routine co-use. Ask the anticoagulation prescriber for a safer analgesic plan and urgent advice if bleeding occurs."},
			"lisinopril": {"severity": "MODERATE", "summary": "NSAIDs can reduce blood-pressure response and may worsen kidney function, especially with dehydration or kidney disease.", "recommendation": "Prefer an appropriate alternative when possible; if combined, use the lowest effective NSAID dose briefly and monitor blood pressure and renal function."},
			"metformin": {"severity": "MODERATE", "summary": "NSAID-related kidney injury can reduce metformin clearance and increase accumulation risk.", "recommendation": "Check renal risk and hydration; reassess metformin during acute kidney injury or severe illness."}
		}
	},
	{
		"id": "amlodipine",
		"generic_name": "Amlodipine",
		"brand_names": ["Norvasc", "Istin"],
		"drug_class": "Dihydropyridine calcium-channel blocker",
		"category": "CARDIOVASCULAR",
		"dosage_forms": ["2.5 mg Tablet", "5 mg Tablet", "10 mg Tablet", "1 mg/mL Oral Suspension"],
		"standard_adult_dose": "5 mg once daily is common; consider 2.5 mg in frail or selected patients and titrate to response.",
		"max_daily_dose": "10 mg once daily.",
		"contraindications": ["Severe hypotension or shock; use caution in severe aortic stenosis.", "Hypersensitivity to amlodipine or product components."],
		"common_side_effects": ["Ankle swelling", "Flushing", "Headache", "Dizziness"],
		"counseling_points": ["Take once daily; benefit may take several days to become noticeable.", "Report troublesome ankle swelling or fainting.", "Continue monitoring blood pressure and do not stop without a care plan."],
		"interactions": {
			"ibuprofen": {"severity": "MINOR", "summary": "Regular NSAID use may blunt antihypertensive effects and contribute to fluid retention.", "recommendation": "Use NSAIDs briefly when appropriate and monitor blood pressure or swelling if treatment continues."}
		}
	},
	{
		"id": "omeprazole",
		"generic_name": "Omeprazole",
		"brand_names": ["Losec", "Prilosec"],
		"drug_class": "Proton-pump inhibitor",
		"category": "OTHER",
		"dosage_forms": ["10 mg Capsule", "20 mg Capsule", "40 mg Capsule", "20 mg Delayed-release Tablet"],
		"standard_adult_dose": "20 mg once daily before a meal is common for uncomplicated reflux; indication and duration vary.",
		"max_daily_dose": "Common labeled regimens use up to 40 mg/day; selected specialist indications differ.",
		"contraindications": ["Hypersensitivity to omeprazole or substituted benzimidazoles.", "Review serious alarm symptoms and prolonged unsupervised use."],
		"common_side_effects": ["Headache", "Abdominal pain", "Nausea", "Diarrhoea"],
		"counseling_points": ["Take before a meal and swallow delayed-release products as directed.", "Seek review for trouble swallowing, vomiting blood, black stools, or unexplained weight loss.", "Review the need for long-term therapy periodically."],
		"interactions": {
			"warfarin": {"severity": "MODERATE", "summary": "Omeprazole may alter warfarin response in some patients.", "recommendation": "Check for a recent start or stop and arrange INR follow-up as appropriate; do not adjust warfarin independently."}
		}
	},
	{
		"id": "azithromycin",
		"generic_name": "Azithromycin",
		"brand_names": ["Zithromax", "Z-Pak"],
		"drug_class": "Macrolide antibiotic",
		"category": "ANTIBIOTICS",
		"dosage_forms": ["250 mg Tablet", "500 mg Tablet", "200 mg/5 mL Oral Suspension", "500 mg Powder for Infusion"],
		"standard_adult_dose": "A common regimen is 500 mg on day 1 then 250 mg daily on days 2–5; indication-specific protocols vary.",
		"max_daily_dose": "Dose and duration are indication-specific; do not exceed the prescribed regimen.",
		"contraindications": ["Previous cholestatic jaundice or hepatic dysfunction caused by azithromycin.", "Macrolide hypersensitivity.", "Use caution with known QT prolongation, significant bradycardia, or electrolyte disturbance."],
		"common_side_effects": ["Diarrhoea", "Nausea", "Abdominal pain", "Headache"],
		"counseling_points": ["Follow the exact prescribed schedule and do not share antibiotics.", "Separate from aluminium- or magnesium-containing antacids according to the product instructions.", "Seek help for fainting, palpitations, severe diarrhoea, or signs of liver injury."],
		"interactions": {
			"warfarin": {"severity": "MAJOR", "summary": "Azithromycin may increase anticoagulant effect or bleeding risk; infection itself can also destabilize INR.", "recommendation": "Contact the anticoagulation service for an individualized INR-monitoring plan and counsel on bleeding signs."},
			"atorvastatin": {"severity": "MODERATE", "summary": "Macrolide treatment can rarely add to statin-associated muscle injury risk; azithromycin has less CYP3A4 inhibition than some other macrolides.", "recommendation": "Review additional risk factors and counsel about muscle symptoms; consider temporary interruption only on prescriber advice."}
		}
	},
	{
		"id": "salbutamol",
		"generic_name": "Salbutamol (Albuterol)",
		"brand_names": ["Ventolin", "Airomir", "ProAir"],
		"drug_class": "Short-acting beta-2 agonist bronchodilator",
		"category": "RESPIRATORY",
		"dosage_forms": ["100 microgram/dose Metered-dose Inhaler", "2.5 mg/2.5 mL Nebuliser Solution", "5 mg/mL Nebuliser Solution"],
		"standard_adult_dose": "Usually 1–2 inhalations (100 micrograms each) when needed; follow the prescribed asthma action plan.",
		"max_daily_dose": "Product and indication dependent; needing more than prescribed or frequent rescue use needs urgent clinical review.",
		"contraindications": ["Hypersensitivity to salbutamol or product components.", "Do not use as the only treatment for severe or rapidly worsening asthma."],
		"common_side_effects": ["Tremor", "Palpitations", "Headache", "Transient muscle cramps"],
		"counseling_points": ["Demonstrate inhaler technique and spacer use where appropriate.", "Keep the reliever accessible and follow the written asthma action plan.", "Increasing use, night waking, or poor relief needs prompt clinical review."],
		"interactions": {}
	},
	{
		"id": "paracetamol_500_tablet",
		"generic_name": "Paracetamol",
		"brand_names": [],
		"drug_class": "Analgesic and antipyretic",
		"category": "ANALGESICS",
		"dosage_forms": ["500 mg Tablet"],
		"standard_adult_dose": "No dose rule is encoded in this source-checked draft; verify current product information and local guidance.",
		"max_daily_dose": "Not listed in this draft. Count all paracetamol-containing products together.",
		"contraindications": ["Hypersensitivity to paracetamol or an excipient in the formulation."],
		"common_side_effects": ["Adverse effects at therapeutic doses are uncommon in the cited training record."],
		"counseling_points": ["Do not take this with another product that also contains paracetamol.", "If too much may have been taken, seek emergency care immediately, even if the person feels well."],
		"source_record_id": "paracetamol_500_tablet",
		"reference_note": "Dosing, paediatric weight bands, hepatic impairment, and acute-overdose management are deliberately not encoded; the in-repository record remains marked for pharmacist review.",
		"interactions": {}
	},
	{
		"id": "oral_rehydration_salts_sachet",
		"generic_name": "Oral rehydration salts",
		"brand_names": [],
		"drug_class": "Oral rehydration therapy",
		"category": "REHYDRATION",
		"dosage_forms": ["20.5 g Sachet"],
		"standard_adult_dose": "Not a single fixed dose. Give small frequent sips and replace ongoing losses; follow the product instructions.",
		"max_daily_dose": "No universal daily maximum is encoded. Dissolve one whole sachet in the exact volume of clean water printed on that product.",
		"contraindications": [],
		"common_side_effects": [],
		"counseling_points": ["Dissolve one whole sachet in the volume of clean water printed on the sachet, not in less.", "Keep giving small frequent sips while diarrhoea continues; seek care if the person cannot drink or keeps vomiting."],
		"source_record_id": "oral_rehydration_salts_sachet",
		"reference_note": "The in-repository record deliberately avoids a fixed reconstitution volume because sachet sizes vary by manufacturer; clinical details remain marked for review.",
		"interactions": {}
	},
	{
		"id": "methotrexate",
		"generic_name": "Methotrexate",
		"brand_names": [],
		"drug_class": "Antimetabolite and immunomodulator",
		"category": "OTHER",
		"dosage_forms": [],
		"standard_adult_dose": "Not established in this training dataset. Methotrexate regimens are indication-specific; confirm the prescribed dose and schedule.",
		"max_daily_dose": "No universal maximum is encoded in this training dataset.",
		"contraindications": [],
		"common_side_effects": [],
		"counseling_points": ["Confirm the indication-specific regimen and schedule against current product information and the treating clinician's plan.", "The training database records a potential interaction with amoxicillin; seek the prescriber's advice and review for toxicity."],
		"reference_note": "This minimal index record is present so the existing amoxicillin interaction pair can be selected and checked. Product forms, dose limits, contraindications, and common adverse effects are not verified in this dataset.",
		"interactions": {}
	}
]


## Return defensive copies so UI code cannot mutate the reference dataset.
static func get_all_drugs() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for value in _DRUGS:
		var drug: Dictionary = value as Dictionary
		result.append(drug.duplicate(true))
	return result


## Search generic, brand, class, category, dosage form, or ID; category filters
## are case-insensitive and accept ALL or one of the dataset category labels.
static func search_drugs(query: String, class_filter: String = "ALL") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var needle := query.strip_edges().to_lower()
	var filter := class_filter.strip_edges().to_upper()
	for value in _DRUGS:
		var drug: Dictionary = value as Dictionary
		var category := str(drug.get("category", "OTHER")).to_upper()
		var drug_class := str(drug.get("drug_class", "")).to_upper()
		if filter != "ALL" and category != filter \
				and not drug_class.contains(filter.replace("_", " ")):
			continue
		if not needle.is_empty() and not _matches_query(drug, needle):
			continue
		result.append(drug.duplicate(true))
	return result


static func get_drug_by_id(drug_id: String) -> Dictionary:
	var target := drug_id.strip_edges().to_lower()
	for value in _DRUGS:
		var drug: Dictionary = value as Dictionary
		if str(drug.get("id", "")).to_lower() == target:
			return drug.duplicate(true)
	return {}


## Pair lookups are symmetric even when an interaction is declared on only one
## medication record. NONE means no direct pair record exists in this dataset.
static func check_pair_interaction(drug_a_id: String, drug_b_id: String) -> Dictionary:
	var a_id := drug_a_id.strip_edges().to_lower()
	var b_id := drug_b_id.strip_edges().to_lower()
	var drug_a := _find_drug(a_id)
	var drug_b := _find_drug(b_id)
	if drug_a.is_empty() or drug_b.is_empty():
		return {
			"drug_a_id": a_id,
			"drug_b_id": b_id,
			"severity": "NONE",
			"summary": "One or both medicines are not present in this training formulary.",
			"recommendation": "Confirm both medicine identities and consult an authoritative clinical reference.",
		}
	if a_id == b_id:
		return {
			"drug_a_id": a_id,
			"drug_b_id": b_id,
			"severity": "NONE",
			"summary": "The same medicine was selected twice; this is a duplicate entry, not a pair interaction.",
			"recommendation": "Remove the duplicate and verify the intended regimen.",
		}

	var interaction: Dictionary = (drug_a.get("interactions", {}) as Dictionary).get(b_id, {}) as Dictionary
	if interaction.is_empty():
		interaction = (drug_b.get("interactions", {}) as Dictionary).get(a_id, {}) as Dictionary
	if interaction.is_empty():
		return {
			"drug_a_id": a_id,
			"drug_b_id": b_id,
			"severity": "NONE",
			"summary": "No direct interaction is listed for this pair in the training dataset.",
			"recommendation": "NONE DETECTED is not proof of safety; assess the patient, full regimen, product information, and local guidance.",
		}
	var result := interaction.duplicate(true)
	result["drug_a_id"] = a_id
	result["drug_b_id"] = b_id
	result["severity"] = str(result.get("severity", "NONE")).to_upper()
	result["summary"] = str(result.get("summary", "Interaction details are not available."))
	result["recommendation"] = str(result.get("recommendation", "Review the pair using a current clinical reference."))
	return result


static func _find_drug(drug_id: String) -> Dictionary:
	for value in _DRUGS:
		var drug: Dictionary = value as Dictionary
		if str(drug.get("id", "")).to_lower() == drug_id:
			return drug
	return {}


static func _matches_query(drug: Dictionary, needle: String) -> bool:
	for field in ["id", "generic_name", "drug_class", "category"]:
		if str(drug.get(field, "")).to_lower().contains(needle):
			return true
	for value in drug.get("brand_names", []):
		if str(value).to_lower().contains(needle):
			return true
	for value in drug.get("dosage_forms", []):
		if str(value).to_lower().contains(needle):
			return true
	return false
