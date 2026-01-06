# SoftEng-template

Template repository, used for NTUA/ECE Software Engineering, 2025-2026

Το αρχείο αυτό περιέχει οδηγίες για το στήσιμο του git repository που θα
χρησιμοποιήσετε. Στο τέλος, θα το αντικαταστήσετε με το `README.md` που
θα περιγράφει το δικό σας project.

# EV Charging Backend & CLI – Full Setup Guide

## Περιγραφή
Το project υλοποιεί backend REST API και CLI client για σύστημα φόρτισης ηλεκτρικών οχημάτων.
Περιλαμβάνει:
- FastAPI backend
- MySQL database
- CLI client (Python)
- Schema, sample data και resetpoints

---

## Απαιτήσεις
- Python 3.10+
- MySQL 8.x
- Git

Έλεγχος:
python3 --version
mysql --version
git --version

Σε Windows, αν δεν υπάρχει python3, χρησιμοποιήστε python.

---

## Δομή Φακέλων
project-root/
backend/main.py
backend/requirements.txt
cli-client/se25XX.py
cli-client/se25XX
cli-client/se25XX.bat
database/schema.sql
database/sample_data.sql
database/resetpoints.json
README.md

---

## Βάση Δεδομένων
mysql -u root -p
SOURCE database/schema.sql;
SOURCE database/sample_data.sql;
EXIT;

---

## Backend Setup

macOS / Linux:
python3 -m venv .venv
source .venv/bin/activate

Windows:
python -m venv .venv
.venv\Scripts\activate

---

pip install -r backend/requirements.txt
pip install requests

---

export DB_HOST=127.0.0.1
export DB_PORT=3306
export DB_USER=root
export DB_PASSWORD=YOUR_PASSWORD
export DB_NAME=ev_charging_db

Windows:
setx DB_HOST 127.0.0.1
setx DB_PORT 3306
setx DB_USER root
setx DB_PASSWORD YOUR_PASSWORD
setx DB_NAME ev_charging_db

---

python3 -m uvicorn backend.main:app --host 127.0.0.1 --port 9876

---

CLI:
python3 cli-client/se25XX.py healthcheck
