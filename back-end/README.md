# Back-end

Ενδεικτικά περιεχόμενα:

- Πηγαίος κώδικας εφαρμογής για εισαγωγή, διαχείριση και
  πρόσβαση σε δεδομένα (backend).
- Database dump (sql ή json)
- Back-end functional tests.
- Back-end unit tests.
- RESTful API.

## Tests
API functional tests are in `back-end/tests/`.

Prerequisites:
- MySQL is running and the schema/data are loaded from `database/schema.sql` and `database/sample_data.sql` (or your usual seed).
- Backend is running (default base URL `http://localhost:9876/api`).

Run:
```bash
pip install -r back-end/requirements.txt
pytest back-end/tests
```

Optional:
- Set `WATTUP_API_BASE` to target a different API base URL.
