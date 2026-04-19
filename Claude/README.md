# Claude Workspace

Everything Claude (the agent) needs to assist on FinVault lives here. This
directory is **not** part of the shipped Xcode project and can be deleted once
development is complete without affecting the app.

## Layout

```
Claude/
├── workflows/   # Markdown SOPs — what to do, step-by-step
├── tools/       # Python scripts for deterministic execution
├── .tmp/        # Disposable intermediates (scraped data, exports). Gitignored.
├── .env.example # Template for API keys; copy to .env (gitignored)
└── README.md    # You are here
```

See `../CLAUDE.md` for the full WAT (Workflows, Agents, Tools) architecture
this folder implements, and `REQUIREMENTS.md` (wherever you keep it) for the
FinVault product spec.

## Removal

When the Xcode project is done, delete this whole folder. The `FinVault/`
sibling directory is the standalone, shippable git repo.
