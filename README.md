# StockSense

A smart web app that helps owners of small and medium supermarkets run their stores and make decisions from data instead of guesswork. It is our final-year software engineering project.

StockSense is **not a cashier (POS) system** and **not a payroll system**. It works on top of the store's existing POS:

- **Now (graduation-project version):** sales data is imported from CSV and Excel files exported by the POS, through the Smart Data Import Engine.
- **Later (production versions):** automatic POS integration through APIs or supported connectors is planned. It is **not implemented yet**. The import layer is designed so it can be added without changing the sales or inventory logic.

On top of that data, it provides:

- sales analysis and demand forecasting;
- inventory management, with **expiry-date tracking for every batch**;
- purchasing, and returns and losses;
- sales targets, financial calculations and reports;
- employee management;
- promotions, recommendations, alerts and a smart assistant.

Its main objectives are to increase profits, **reduce food waste from expired products**, **minimize inventory losses** and stock-outs, and support decisions with data.

It serves many stores, and each store's data is fully isolated.

- What we build and why: [intent.md](intent.md), the source of truth for scope.
- Requirements: [docs/SRS.docx](docs/SRS.docx).
- Architecture and database diagrams: [docs/diagrams/](docs/diagrams/README.md).

## Repository structure

| Folder | What it holds |
|---|---|
| [backend/](backend/README.md) | The Django + DRF backend: the 17 modules, the Celery jobs and the simulator |
| [frontend/](frontend/README.md) | The React + TypeScript single-page app |
| [ai/](ai/README.md) | The AI Service Layer between the system and the language model |
| [docs/](docs/README.md) | The SRS and the diagrams |
| [scripts/](scripts/issue.sh) | Team tools, such as moving an issue on the project board |
| [.github/](.github/) | Issue and pull request templates, and GitHub Actions workflows |

## Requirements

Install these on your machine:

- **Git**.
- **Docker Desktop**, which includes Docker Compose. Everything will run in containers, including your own local PostgreSQL.
- **uv**, which manages the Python version and dependencies of the backend.
- **Node.js** (LTS), for the frontend.
- **GitHub CLI (`gh`)**, for `scripts/issue.sh`.

The exact Python and Node.js versions will be pinned in the repository when the backend (#8) and the frontend (#9) are created.

## Setup

1. Clone the repository and enter it:

   ```bash
   git clone https://github.com/demadabbagh/FinalProject.git
   cd FinalProject
   ```

2. Create your own environment file:

   ```bash
   cp .env.example .env
   ```

   Replace every `change-me` with your own value. `.env` is ignored by Git. Never commit it, and never put real values in `.env.example`.

3. Sign in to GitHub and allow access to the project board:

   ```bash
   gh auth login
   gh auth refresh -s project
   ```

## How to run it

> **Not available yet.** There is no code to run at this stage. These issues add the commands to this section:
>
> - **#8** (Django project): start the API and run the backend checks.
> - **#9** (React project): start the frontend and run the frontend checks.
> - **#10** (Docker Compose): start the whole system with one command.

## How we work

The full rules are in [CLAUDE.md](CLAUDE.md). In short:

- **Scope:** [intent.md](intent.md) decides what is built. Anything that is not in it is agreed by the team first, and intent.md is updated.
- **Branches:** one branch per issue, merged through a pull request. Nobody pushes directly to `main`.
- **Pull requests:** fill in the [template](.github/pull_request_template.md). A pull request is merged only when all checks pass.
- **Tests:** every feature ships with tests.
- **Board:** move your issues with [scripts/issue.sh](scripts/issue.sh):

  ```bash
  scripts/issue.sh start 12    # In progress, assigned to you
  scripts/issue.sh review 12   # In review, when the pull request is open
  scripts/issue.sh list        # who works on what
  ```

- **Language:** code, comments, commit messages and documents are in English. The app itself is in Hebrew, Arabic and English.
