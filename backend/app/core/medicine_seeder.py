import asyncio
import re
import uuid

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.bulk_medicine_importer import DATA_DIR, import_medicines
from app.core.database import AsyncSessionLocal
from app.models.medicine import MedicineCatalog


_PRODUCT_GROUPS = [
    (
        "Paracetamol 500mg",
        "Tablet",
        "Pain and fever relief",
        False,
        [
            ("Napa", "Beximco Pharmaceuticals Ltd.", 1.20),
            ("Ace", "Square Pharmaceuticals PLC", 1.20),
            ("Renova", "Opsonin Pharma Limited", 1.20),
            ("Fast", "ACME Laboratories Ltd.", 1.20),
            ("Pyren", "ACI Limited", 1.20),
            ("Paracil", "Opsonin Pharma Limited", 1.20),
            ("Reset", "Healthcare Pharmaceuticals Ltd.", 1.20),
        ],
    ),
    (
        "Paracetamol 650mg",
        "Tablet",
        "Pain and fever relief",
        False,
        [
            ("Napa Extend", "Beximco Pharmaceuticals Ltd.", 2.00),
            ("Ace XR", "Square Pharmaceuticals PLC", 2.00),
            ("Renova XR", "Opsonin Pharma Limited", 2.00),
        ],
    ),
    (
        "Paracetamol 120mg/5ml",
        "Oral suspension",
        "Pain and fever relief",
        False,
        [
            ("Napa Syrup", "Beximco Pharmaceuticals Ltd.", 25.00),
            ("Ace Syrup", "Square Pharmaceuticals PLC", 25.00),
            ("Renova Syrup", "Opsonin Pharma Limited", 25.00),
            ("Fast Syrup", "ACME Laboratories Ltd.", 25.00),
        ],
    ),
    (
        "Paracetamol 250mg/5ml",
        "Oral suspension",
        "Pain and fever relief",
        False,
        [
            ("Napa DS", "Beximco Pharmaceuticals Ltd.", 35.00),
            ("Ace DS", "Square Pharmaceuticals PLC", 35.00),
            ("Renova DS", "Opsonin Pharma Limited", 35.00),
        ],
    ),
    (
        "Paracetamol 500mg + Caffeine 65mg",
        "Tablet",
        "Pain relief",
        False,
        [
            ("Napa Extra", "Beximco Pharmaceuticals Ltd.", 2.00),
            ("Ace Plus", "Square Pharmaceuticals PLC", 2.00),
            ("Renova Plus", "Opsonin Pharma Limited", 2.00),
            ("Fast Plus", "ACME Laboratories Ltd.", 2.00),
        ],
    ),
    (
        "Ibuprofen 400mg",
        "Tablet",
        "Pain and inflammation relief",
        True,
        [
            ("Ibufen", "Square Pharmaceuticals PLC", 3.00),
            ("Ibuprofen", "Beximco Pharmaceuticals Ltd.", 3.00),
            ("Ibrofen", "Incepta Pharmaceuticals Ltd.", 3.00),
        ],
    ),
    (
        "Diclofenac sodium 50mg",
        "Tablet",
        "Pain and inflammation relief",
        True,
        [
            ("Voltalin", "Square Pharmaceuticals PLC", 2.50),
            ("Diclo", "Beximco Pharmaceuticals Ltd.", 2.50),
            ("Diclomax", "Aristopharma Ltd.", 2.50),
        ],
    ),
    (
        "Naproxen 250mg",
        "Tablet",
        "Pain and inflammation relief",
        True,
        [
            ("Naprox", "Square Pharmaceuticals PLC", 3.00),
            ("Naprosyn", "Renata PLC", 3.00),
            ("Naxen", "Incepta Pharmaceuticals Ltd.", 3.00),
        ],
    ),
    (
        "Omeprazole 20mg",
        "Capsule",
        "Acid-related stomach conditions",
        True,
        [
            ("Seclo", "Square Pharmaceuticals PLC", 6.00),
            ("Losectil", "Eskayef Pharmaceuticals Ltd.", 5.00),
            ("Omenix", "Incepta Pharmaceuticals Ltd.", 5.00),
            ("Omep", "Beximco Pharmaceuticals Ltd.", 5.00),
        ],
    ),
    (
        "Esomeprazole 20mg",
        "EC Capsule",
        "Acid-related stomach conditions",
        True,
        [
            ("Sergel", "Healthcare Pharmaceuticals Ltd.", 7.00),
            ("Exium", "Radiant Pharmaceuticals Ltd.", 9.00),
            ("Esoral", "Square Pharmaceuticals PLC", 7.00),
            ("Nexum", "Beximco Pharmaceuticals Ltd.", 7.00),
        ],
    ),
    (
        "Esomeprazole 20mg",
        "EC Tablet",
        "Acid-related stomach conditions",
        True,
        [
            ("Maxpro", "Renata PLC", 7.00),
        ],
    ),
    (
        "Pantoprazole 40mg",
        "Tablet",
        "Acid-related stomach conditions",
        True,
        [
            ("Pantonix", "Square Pharmaceuticals PLC", 7.00),
            ("Pantobex", "Beximco Pharmaceuticals Ltd.", 7.00),
            ("Pantoloc", "Healthcare Pharmaceuticals Ltd.", 7.00),
            ("Panto", "Incepta Pharmaceuticals Ltd.", 7.00),
        ],
    ),
    (
        "Rabeprazole 20mg",
        "Tablet",
        "Acid-related stomach conditions",
        True,
        [
            ("Rabeca", "Square Pharmaceuticals PLC", 7.00),
            ("Rabifast", "Incepta Pharmaceuticals Ltd.", 7.00),
            ("Rebec", "Beximco Pharmaceuticals Ltd.", 7.00),
        ],
    ),
    (
        "Lansoprazole 30mg",
        "Capsule",
        "Acid-related stomach conditions",
        True,
        [
            ("Lansec", "Beximco Pharmaceuticals Ltd.", 6.00),
            ("Lansina", "Renata PLC", 6.00),
            ("Lanso", "ACI Limited", 6.00),
        ],
    ),
    (
        "Famotidine 20mg",
        "Tablet",
        "Acid-related stomach conditions",
        True,
        [
            ("Famotack", "Renata PLC", 3.00),
            ("Famotid", "Square Pharmaceuticals PLC", 3.00),
            ("Peptica", "ACI Limited", 3.00),
        ],
    ),
    (
        "Domperidone 10mg",
        "Tablet",
        "Nausea and vomiting",
        True,
        [
            ("Motigut", "Square Pharmaceuticals PLC", 3.00),
            ("Domperon", "Incepta Pharmaceuticals Ltd.", 3.00),
            ("Domiren", "Beximco Pharmaceuticals Ltd.", 3.00),
            ("Motilon", "Opsonin Pharma Limited", 3.00),
        ],
    ),
    (
        "Amoxicillin 500mg",
        "Capsule",
        "Bacterial infections",
        True,
        [
            ("Moxacil", "Square Pharmaceuticals PLC", 8.00),
            ("Amolin", "Incepta Pharmaceuticals Ltd.", 8.00),
            ("Amoxi", "Beximco Pharmaceuticals Ltd.", 8.00),
        ],
    ),
    (
        "Azithromycin 500mg",
        "Tablet",
        "Bacterial infections",
        True,
        [
            ("Zimax", "Square Pharmaceuticals PLC", 35.00),
            ("Azithrocin", "Beximco Pharmaceuticals Ltd.", 35.00),
            ("Azin", "Incepta Pharmaceuticals Ltd.", 35.00),
            ("Zithrox", "Renata PLC", 35.00),
        ],
    ),
    (
        "Cefixime 200mg",
        "Capsule",
        "Bacterial infections",
        True,
        [
            ("Cef-3", "Square Pharmaceuticals PLC", 35.00),
            ("Cefix", "Beximco Pharmaceuticals Ltd.", 35.00),
            ("Fix-A", "Aristopharma Ltd.", 35.00),
            ("Cefim", "Incepta Pharmaceuticals Ltd.", 35.00),
        ],
    ),
    (
        "Cefuroxime 500mg",
        "Tablet",
        "Bacterial infections",
        True,
        [
            ("Zuroxime", "Square Pharmaceuticals PLC", 35.00),
            ("Cefurox", "Beximco Pharmaceuticals Ltd.", 35.00),
            ("Cefuro", "Incepta Pharmaceuticals Ltd.", 35.00),
        ],
    ),
    (
        "Ciprofloxacin 500mg",
        "Tablet",
        "Bacterial infections",
        True,
        [
            ("Ciprocin", "Square Pharmaceuticals PLC", 10.00),
            ("Cipro", "Beximco Pharmaceuticals Ltd.", 10.00),
            ("Ciprin", "Incepta Pharmaceuticals Ltd.", 10.00),
        ],
    ),
    (
        "Metronidazole 400mg",
        "Tablet",
        "Certain bacterial and protozoal infections",
        True,
        [
            ("Filmet", "Square Pharmaceuticals PLC", 2.00),
            ("Metro", "Beximco Pharmaceuticals Ltd.", 2.00),
            ("Metryl", "Incepta Pharmaceuticals Ltd.", 2.00),
        ],
    ),
    (
        "Doxycycline 100mg",
        "Capsule",
        "Bacterial infections",
        True,
        [
            ("Doxicap", "Square Pharmaceuticals PLC", 3.00),
            ("Doxin", "Beximco Pharmaceuticals Ltd.", 3.00),
            ("Doxycin", "Incepta Pharmaceuticals Ltd.", 3.00),
        ],
    ),
    (
        "Cephradine 500mg",
        "Capsule",
        "Bacterial infections",
        True,
        [
            ("Cephradine", "Square Pharmaceuticals PLC", 12.00),
            ("Radin", "Incepta Pharmaceuticals Ltd.", 12.00),
            ("Radicef", "Aristopharma Ltd.", 12.00),
        ],
    ),
    (
        "Cefpodoxime 200mg",
        "Tablet",
        "Bacterial infections",
        True,
        [
            ("Cefodox", "Square Pharmaceuticals PLC", 25.00),
            ("Podox", "Incepta Pharmaceuticals Ltd.", 25.00),
            ("Cefpod", "Beximco Pharmaceuticals Ltd.", 25.00),
        ],
    ),
    (
        "Metformin 500mg",
        "Tablet",
        "Type 2 diabetes",
        True,
        [
            ("Comet", "Square Pharmaceuticals PLC", 5.00),
            ("Bigmet", "Beximco Pharmaceuticals Ltd.", 5.00),
            ("Informet", "Incepta Pharmaceuticals Ltd.", 5.00),
            ("Metfo", "Opsonin Pharma Limited", 5.00),
        ],
    ),
    (
        "Metformin 850mg",
        "Tablet",
        "Type 2 diabetes",
        True,
        [
            ("Comet 850", "Square Pharmaceuticals PLC", 7.00),
            ("Bigmet 850", "Beximco Pharmaceuticals Ltd.", 7.00),
            ("Informet 850", "Incepta Pharmaceuticals Ltd.", 7.00),
        ],
    ),
    (
        "Metformin 1000mg",
        "Tablet",
        "Type 2 diabetes",
        True,
        [
            ("Comet 1000", "Square Pharmaceuticals PLC", 8.00),
            ("Bigmet 1000", "Beximco Pharmaceuticals Ltd.", 8.00),
            ("Informet 1000", "Incepta Pharmaceuticals Ltd.", 8.00),
        ],
    ),
    (
        "Gliclazide 80mg",
        "Tablet",
        "Type 2 diabetes",
        True,
        [
            ("Comprid", "Square Pharmaceuticals PLC", 6.00),
            ("Gliclazide", "Beximco Pharmaceuticals Ltd.", 6.00),
            ("Gliclaz", "Incepta Pharmaceuticals Ltd.", 6.00),
        ],
    ),
    (
        "Glimepiride 2mg",
        "Tablet",
        "Type 2 diabetes",
        True,
        [
            ("Amaryl", "Square Pharmaceuticals PLC", 8.00),
            ("Glimet", "Beximco Pharmaceuticals Ltd.", 8.00),
            ("Glimer", "Incepta Pharmaceuticals Ltd.", 8.00),
        ],
    ),
    (
        "Sitagliptin 50mg",
        "Tablet",
        "Type 2 diabetes",
        True,
        [
            ("Januvia", "Square Pharmaceuticals PLC", 25.00),
            ("Sitavia", "Incepta Pharmaceuticals Ltd.", 25.00),
            ("Sita", "Beximco Pharmaceuticals Ltd.", 25.00),
        ],
    ),
    (
        "Dapagliflozin 10mg",
        "Tablet",
        "Type 2 diabetes",
        True,
        [
            ("Dapazin", "Square Pharmaceuticals PLC", 35.00),
            ("Dapaflo", "Incepta Pharmaceuticals Ltd.", 35.00),
            ("Dapox", "Beximco Pharmaceuticals Ltd.", 35.00),
        ],
    ),
    (
        "Insulin glargine 100IU/ml",
        "Injection",
        "Diabetes requiring insulin",
        True,
        [
            ("Basaglar", "Incepta Pharmaceuticals Ltd.", 900.00),
            ("Glarine", "Square Pharmaceuticals PLC", 900.00),
        ],
    ),
    (
        "Amlodipine 5mg",
        "Tablet",
        "High blood pressure and angina",
        True,
        [
            ("Amdocal", "Square Pharmaceuticals PLC", 5.00),
            ("Amlopin", "Beximco Pharmaceuticals Ltd.", 5.00),
            ("Amlodip", "Incepta Pharmaceuticals Ltd.", 5.00),
            ("Amlovas", "Renata PLC", 5.00),
        ],
    ),
    (
        "Losartan 50mg",
        "Tablet",
        "High blood pressure",
        True,
        [
            ("Angilock", "Square Pharmaceuticals PLC", 8.00),
            ("Losar", "Beximco Pharmaceuticals Ltd.", 8.00),
            ("Losart", "Incepta Pharmaceuticals Ltd.", 8.00),
        ],
    ),
    (
        "Telmisartan 40mg",
        "Tablet",
        "High blood pressure",
        True,
        [
            ("Telma", "Square Pharmaceuticals PLC", 10.00),
            ("Telmipress", "Beximco Pharmaceuticals Ltd.", 10.00),
            ("Telmitan", "Incepta Pharmaceuticals Ltd.", 10.00),
        ],
    ),
    (
        "Bisoprolol 5mg",
        "Tablet",
        "High blood pressure and certain heart conditions",
        True,
        [
            ("Bisocor", "Square Pharmaceuticals PLC", 8.00),
            ("Bisopro", "Beximco Pharmaceuticals Ltd.", 8.00),
            ("Bisotab", "Incepta Pharmaceuticals Ltd.", 8.00),
        ],
    ),
    (
        "Atenolol 50mg",
        "Tablet",
        "High blood pressure and angina",
        True,
        [
            ("Tenoloc", "Square Pharmaceuticals PLC", 4.00),
            ("Atenol", "Beximco Pharmaceuticals Ltd.", 4.00),
            ("Aten", "Incepta Pharmaceuticals Ltd.", 4.00),
        ],
    ),
    (
        "Atorvastatin 20mg",
        "Tablet",
        "High cholesterol and cardiovascular risk reduction",
        True,
        [
            ("Anzitor", "Square Pharmaceuticals PLC", 12.00),
            ("Atova", "Beximco Pharmaceuticals Ltd.", 12.00),
            ("Atorva", "Incepta Pharmaceuticals Ltd.", 12.00),
        ],
    ),
    (
        "Clopidogrel 75mg",
        "Tablet",
        "Prevention of blood clots",
        True,
        [
            ("Clopid", "Square Pharmaceuticals PLC", 12.00),
            ("Clopilet", "Beximco Pharmaceuticals Ltd.", 12.00),
            ("Clorel", "Incepta Pharmaceuticals Ltd.", 12.00),
        ],
    ),
    (
        "Aspirin 75mg",
        "Tablet",
        "Prevention of blood clots when prescribed",
        True,
        [
            ("Ecosprin", "Square Pharmaceuticals PLC", 1.50),
            ("Cardiprin", "Beximco Pharmaceuticals Ltd.", 1.50),
            ("Aspicot", "Incepta Pharmaceuticals Ltd.", 1.50),
        ],
    ),
    (
        "Ramipril 5mg",
        "Capsule",
        "High blood pressure and certain heart conditions",
        True,
        [
            ("Ramace", "Square Pharmaceuticals PLC", 8.00),
            ("Ramipril", "Beximco Pharmaceuticals Ltd.", 8.00),
            ("Ramipro", "Incepta Pharmaceuticals Ltd.", 8.00),
        ],
    ),
    (
        "Montelukast 10mg",
        "Tablet",
        "Asthma prevention and allergic rhinitis",
        True,
        [
            ("Monas", "Square Pharmaceuticals PLC", 12.00),
            ("Montair", "Incepta Pharmaceuticals Ltd.", 12.00),
            ("Montene", "Beximco Pharmaceuticals Ltd.", 12.00),
            ("Monocast", "Opsonin Pharma Limited", 12.00),
        ],
    ),
    (
        "Salbutamol 100mcg/dose",
        "Metered-dose inhaler",
        "Relief of bronchospasm",
        True,
        [
            ("Azmasol", "Beximco Pharmaceuticals Ltd.", 250.00),
            ("Salbu", "Square Pharmaceuticals PLC", 250.00),
            ("Ventolin", "Incepta Pharmaceuticals Ltd.", 250.00),
        ],
    ),
    (
        "Salbutamol 2mg",
        "Tablet",
        "Relief of bronchospasm",
        True,
        [
            ("Azmasol Tablet", "Beximco Pharmaceuticals Ltd.", 2.00),
            ("Salbu Tablet", "Square Pharmaceuticals PLC", 2.00),
            ("Salbutamol", "Incepta Pharmaceuticals Ltd.", 2.00),
        ],
    ),
    (
        "Theophylline 200mg",
        "Tablet",
        "Maintenance treatment of airway disease",
        True,
        [
            ("Theolin", "Square Pharmaceuticals PLC", 4.00),
            ("Theophylline", "Beximco Pharmaceuticals Ltd.", 4.00),
            ("Theo-A", "Aristopharma Ltd.", 4.00),
        ],
    ),
    (
        "Budesonide 200mcg/dose",
        "Dry-powder inhaler",
        "Asthma maintenance treatment",
        True,
        [
            ("Budicort", "Square Pharmaceuticals PLC", 450.00),
            ("Budeson", "Beximco Pharmaceuticals Ltd.", 450.00),
            ("Budair", "Incepta Pharmaceuticals Ltd.", 450.00),
        ],
    ),
    (
        "Cetirizine 10mg",
        "Tablet",
        "Allergic rhinitis and urticaria",
        False,
        [
            ("Alatrol", "Square Pharmaceuticals PLC", 2.00),
            ("Acitrin", "ACI Limited", 2.00),
            ("Cetizin", "Incepta Pharmaceuticals Ltd.", 2.00),
            ("Cetrin", "Renata PLC", 2.00),
        ],
    ),
    (
        "Fexofenadine 120mg",
        "Tablet",
        "Allergic rhinitis and urticaria",
        False,
        [
            ("Fexo", "Square Pharmaceuticals PLC", 8.00),
            ("Fexofast", "Beximco Pharmaceuticals Ltd.", 8.00),
            ("Fexofen", "Incepta Pharmaceuticals Ltd.", 8.00),
        ],
    ),
    (
        "Loratadine 10mg",
        "Tablet",
        "Allergic rhinitis and urticaria",
        False,
        [
            ("Lorat", "Square Pharmaceuticals PLC", 3.00),
            ("Lora", "Beximco Pharmaceuticals Ltd.", 3.00),
            ("Loratin", "Incepta Pharmaceuticals Ltd.", 3.00),
        ],
    ),
    (
        "Desloratadine 5mg",
        "Tablet",
        "Allergic rhinitis and urticaria",
        False,
        [
            ("Deslor", "Square Pharmaceuticals PLC", 5.00),
            ("Desodin", "Beximco Pharmaceuticals Ltd.", 5.00),
            ("Desora", "Incepta Pharmaceuticals Ltd.", 5.00),
        ],
    ),
    (
        "Zinc sulfate monohydrate 20mg",
        "Dispersible tablet",
        "Zinc supplementation during acute diarrhea",
        False,
        [
            ("Zif-CI", "Square Pharmaceuticals PLC", 2.00),
            ("Zinc", "Beximco Pharmaceuticals Ltd.", 2.00),
            ("Zinc-B", "Incepta Pharmaceuticals Ltd.", 2.00),
        ],
    ),
    (
        "Oral rehydration salts 27.9g",
        "Powder sachet",
        "Oral rehydration for fluid loss",
        False,
        [
            ("Orsaline-N", "Square Pharmaceuticals PLC", 8.00),
            ("Orsaline", "Beximco Pharmaceuticals Ltd.", 8.00),
            ("Orsaline N", "Incepta Pharmaceuticals Ltd.", 8.00),
        ],
    ),
    (
        "Vitamin A 200000IU",
        "Soft gelatin capsule",
        "Vitamin A supplementation",
        False,
        [
            ("A-Vit", "Square Pharmaceuticals PLC", 5.00),
            ("Vitamin A", "Beximco Pharmaceuticals Ltd.", 5.00),
        ],
    ),
    (
        "Cholecalciferol 1000IU",
        "Tablet",
        "Vitamin D supplementation",
        False,
        [
            ("D-Rise", "Square Pharmaceuticals PLC", 8.00),
            ("D-Vit", "Beximco Pharmaceuticals Ltd.", 8.00),
            ("D-Sun", "Incepta Pharmaceuticals Ltd.", 8.00),
        ],
    ),
    (
        "Calcium carbonate 500mg + Cholecalciferol 200IU",
        "Tablet",
        "Calcium and vitamin D supplementation",
        False,
        [
            ("Calbo-D", "Square Pharmaceuticals PLC", 10.00),
            ("Coralcal-D", "Beximco Pharmaceuticals Ltd.", 10.00),
            ("Calci-D", "Incepta Pharmaceuticals Ltd.", 10.00),
        ],
    ),
    (
        "Folic acid 5mg",
        "Tablet",
        "Folate supplementation",
        False,
        [
            ("Folic", "Square Pharmaceuticals PLC", 1.00),
            ("Folvite", "Beximco Pharmaceuticals Ltd.", 1.00),
            ("Folate", "Incepta Pharmaceuticals Ltd.", 1.00),
        ],
    ),
    (
        "Thiamine 100mg",
        "Tablet",
        "Thiamine supplementation",
        False,
        [
            ("Thiamin", "Square Pharmaceuticals PLC", 3.00),
            ("Thiamine", "Beximco Pharmaceuticals Ltd.", 3.00),
            ("Thiamin-B", "Incepta Pharmaceuticals Ltd.", 3.00),
        ],
    ),
    (
        "Ferrous fumarate 200mg + Folic acid 0.5mg",
        "Tablet",
        "Iron and folate supplementation",
        False,
        [
            ("Ferro-F", "Square Pharmaceuticals PLC", 4.00),
            ("Feofol", "Beximco Pharmaceuticals Ltd.", 4.00),
            ("Iron-F", "Incepta Pharmaceuticals Ltd.", 4.00),
        ],
    ),
    (
        "Ascorbic acid 250mg",
        "Tablet",
        "Vitamin C supplementation",
        False,
        [
            ("Ceevit", "Square Pharmaceuticals PLC", 2.00),
            ("C-Vit", "Beximco Pharmaceuticals Ltd.", 2.00),
            ("Cevit", "Incepta Pharmaceuticals Ltd.", 2.00),
        ],
    ),
]


def _strength_from_generic(generic_name: str) -> str:
    strengths = re.findall(
        r"\d+(?:\.\d+)?\s*(?:mg|mcg|g|IU)"
        r"(?:\s*/\s*(?:\d+(?:\.\d+)?\s*)?ml)?"
        r"(?:\s*/\s*dose)?",
        generic_name,
        flags=re.IGNORECASE,
    )
    return " + ".join(strengths) if strengths else "Standard formulation"

SAMPLE_MEDICINES = [
    {
        "brand_name": brand_name,
        "generic_name": generic_name,
        "manufacturer": manufacturer,
        "strength": _strength_from_generic(generic_name),
        "dosage_form": dosage_form,
        "barcode": None,
        "mrp": mrp,
        "description": (
            f"Sample data: listed use is {indications}. "
            "Confirm medicine selection and current price with a pharmacist."
        ),
        "requires_prescription": requires_prescription,
        "extra_data": {
            "indications": indications,
            "data_label": "Sample data",
            "mrp_note": "Illustrative seed price; confirm current MRP before use.",
        },
    }
    for generic_name, dosage_form, indications, requires_prescription, products
    in _PRODUCT_GROUPS
    for brand_name, manufacturer, mrp in products
]


async def seed_medicines(db: AsyncSession) -> None:
    if (DATA_DIR / "medicine.csv").is_file():
        await import_medicines(db, DATA_DIR)
        return

    await seed_sample_medicines(db)


async def seed_sample_medicines(db: AsyncSession) -> None:
    existing_result = await db.execute(
        select(MedicineCatalog).where(
            MedicineCatalog.brand_name.in_(
                {medicine["brand_name"] for medicine in SAMPLE_MEDICINES}
            )
        )
    )
    existing_by_key = {
        (medicine.brand_name, medicine.dosage_form): medicine
        for medicine in existing_result.scalars().all()
    }

    for med_data in SAMPLE_MEDICINES:
        key = (med_data["brand_name"], med_data["dosage_form"])
        existing = existing_by_key.get(key)
        if existing is None:
            existing = MedicineCatalog(
                id=uuid.uuid4(),
                **med_data,
                is_active=True,
            )
            db.add(existing)
            existing_by_key[key] = existing
            print(f"Sample data: added medicine {med_data['brand_name']}")
            continue

        for field, value in med_data.items():
            setattr(existing, field, value)
        existing.is_active = True
        print(f"Sample data: refreshed medicine {med_data['brand_name']}")

    await db.commit()
    print(
        "Sample data medicine seeding complete: "
        f"{len(SAMPLE_MEDICINES)} medicines processed."
    )


async def run_seeder():
    async with AsyncSessionLocal() as db:
        await seed_medicines(db)


if __name__ == "__main__":
    asyncio.run(run_seeder())
