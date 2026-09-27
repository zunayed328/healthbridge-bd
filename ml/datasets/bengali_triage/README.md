# Bengali Triage Dataset — DS-1
## HealthBridge BD Capstone — BUBT

### Purpose
Training data for the Federated Bengali Symptom Triage Classifier.
This dataset is used to train a model that categorizes Bengali
symptom descriptions into triage levels.

### Label Definitions

| Label | Meaning | Example |
|-------|---------|---------|
| emergency | Life-threatening, call ambulance now | Chest pain, loss of consciousness |
| urgent | See doctor within hours | High fever 3+ days, severe vomiting |
| routine | Book appointment this week | Regular checkup, mild symptoms |
| self_care | Rest and home remedies sufficient | Common cold, mild headache |
| insufficient | Not enough information to triage | Vague or unclear complaints |

### Data Sources
- synthetic: Created by project team for training purposes
- public_who: Based on WHO public health guidelines
- public_dghs: Based on DGHS public documents

### Format
Each example is a JSON object with:
- text: Bengali symptom description (free text)
- label: One of the 5 triage categories
- source: Data source label

### Target
- Minimum 500 examples total
- Minimum 100 per category
- Current count: see examples.json

### Ethics
- No real patient data used
- All synthetic examples created by project team
- Labels reviewed by team members
- Will be reviewed by medical advisor before model deployment

### Disclaimer
This dataset is for research and educational purposes only.
The trained model is NOT a replacement for medical advice.
