# CLI client

Ενδεικτικά περιεχόμενα:

- Command line interface (CLI).
- CLI functional tests.
- CLI unit tests.

## Tests
CLI functional tests are in `cli-client/tests/`.

Prerequisites:
- Backend is running (default base URL `http://localhost:9876/api`).
- Database is loaded (tests call `/admin/resetpoints` before each test).

Run:
```bash
pip install -r back-end/requirements.txt
pytest cli-client/tests
```

Optional:
- Set `WATTUP_API_BASE` to target a different API base URL.
