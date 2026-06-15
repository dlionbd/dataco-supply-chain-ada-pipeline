# =====================================================================
# DataCo Supply Chain ADA Pipeline — one-command setup (macOS / Linux)
#
# Quick start (after cloning and placing the dataset in data/):
#     make setup
#
# Run `make help` for the full list of targets.
# Windows users: see setup.ps1 instead.
# =====================================================================

.PHONY: help setup db-up db-down etl sql reset clean check-data check-tools

PYTHON      := python3
VENV        := .venv
VENV_PYTHON := $(VENV)/bin/python
VENV_PIP    := $(VENV)/bin/pip
DATASET     := data/DataCoSupplyChainDataset.csv
DB_CONTAINER := dataco-pg
PSQL        := docker exec -i $(DB_CONTAINER) psql -U dataco -d supply_chain

help:  ## Show this help
	@echo "Available targets:"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
	  | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}'

check-tools:  ## Verify docker and python are installed
	@command -v docker >/dev/null 2>&1 || { echo "ERROR: docker not found. Install Docker Desktop."; exit 1; }
	@command -v $(PYTHON) >/dev/null 2>&1 || { echo "ERROR: $(PYTHON) not found."; exit 1; }
	@echo "Tools OK."

check-data:  ## Verify the DataCo CSV is in data/
	@test -f $(DATASET) || { \
	  echo "ERROR: $(DATASET) not found."; \
	  echo "Download from https://www.kaggle.com/datasets/shashwatwork/dataco-smart-supply-chain-for-big-data-analysis"; \
	  echo "and place DataCoSupplyChainDataset.csv in the data/ folder."; \
	  exit 1; \
	}
	@echo "Dataset found."

db-up: check-tools  ## Start the PostgreSQL container and wait for readiness
	docker compose up -d
	@echo "Waiting for Postgres to accept connections..."
	@for i in $$(seq 1 30); do \
	  if docker exec $(DB_CONTAINER) pg_isready -U dataco -d supply_chain >/dev/null 2>&1; then \
	    echo "Postgres ready."; exit 0; \
	  fi; \
	  sleep 1; \
	done; \
	echo "ERROR: Postgres did not become ready in 30s."; exit 1

db-down:  ## Stop the PostgreSQL container (data volume preserved)
	docker compose down

$(VENV): python/requirements.txt
	$(PYTHON) -m venv $(VENV)
	$(VENV_PIP) install --upgrade pip
	$(VENV_PIP) install -r python/requirements.txt
	@touch $(VENV)

etl: check-data db-up $(VENV)  ## Run the Python ETL into orders_raw
	$(VENV_PYTHON) python/etl.py

sql:  ## Build fact_orders and the 5 analytical views
	@echo "Creating fact_orders..."
	$(PSQL) < sql/01_create_table.sql
	@echo "Creating views..."
	$(PSQL) < sql/02_create_views.sql
	@echo "Verifying views..."
	@$(PSQL) -c "\dv"

setup: etl sql  ## End-to-end setup: db + ETL + SQL views
	@echo ""
	@echo "================================================================"
	@echo " Setup complete."
	@echo " Open powerbi/Dashboard.pbix in Power BI Desktop and refresh."
	@echo "================================================================"

reset:  ## Drop the database volume and re-run the full setup
	docker compose down -v
	$(MAKE) setup

clean:  ## Remove the virtualenv and stop containers (data volume preserved)
	rm -rf $(VENV)
	docker compose down
