"""ACEest Fitness & Gym - application entry point.

Production (Docker / Kubernetes) runs ``gunicorn ACEest_Fitness:app``.
For local development run ``python ACEest_Fitness.py``.

The HTTP layer is in app.py and the business rules are in fitness.py.
"""

import os

from app import APP_VERSION, create_app

__version__ = APP_VERSION

app = create_app()

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.environ.get("PORT", "5000")))
