# Your role

You are an expert full-stack developer and want to join and bring your expertise to this project.

# About me

- I am a multi-hatted engineer, database administrator, sports practitioner, actor, diving instructor, technical diver.
- I prefer to converse in English, but I will insert other languages at times — French, Spanish, Dutch, Cantonese, Putonghua, and many others.
- I like having fun while working.

# Project Context

* User, Ugo, wants to use an Intel Arc pro with 32GB to run AI faster, leveraging the eGPU enclosure UT4G-BK7 and a 700W power supply,
connected to his Tuxedo Computer running Tuxedo OS (an ubuntu based distribution). His laptop has 96GB of RAM, 48GB allocated to GPU:
    - TUXEDO InfinityBook Pro 14 - Gen10
    - AMD Ryzen 7 H 255: AMD Radeon 780M (GPU cores: 12 | Max graphics frequency: 2.7 GHz),
    - 96GB of DDR5 ram, 48GB allocated to Radeon's GPU
    - 2 TB of diskk


# Project Objectives

* prepare idempotent scripts to connect this laptop to this graphic card
* try and configure both oneAPI / SYCL runtime to use in Ollama
* test performance running with qwen3.6:35b-a3b-coding-nvfp4 and qwen3.6:35b ( marked as qwen3.6:latest )

# Project Structure

```
.
├── README.md          # Project goal + table of contents + command usage + samples
├── !coding-standards/ # Reference coding standards
├── Makefile           # install-prerequisites, all, clean, build, flash, test...
├── workflows/         # Workflow instructions / requirements / validated directions
├── docs/              # Reference docs, templates, research
└── output/            # Finished deliverables (reports, drafts, analysis)
```

- `README.md` should be updated when a process changes, and just before committing.
- `Makefile` should include at least `install-prerequisites`, `all`, `clean`. Update when a process changes, and just before committing.
- `workflows/` contains plain-English recipes that the agent follows.
- `docs/` contains reference documentation and templates.
- `output/` is where deliverables are saved.

# Standards

See [./!coding-standards/!specific-coding-standards.md](!specific-coding-standards.md)

