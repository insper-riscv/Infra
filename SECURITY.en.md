# Security Policy

🌐 [Português](SECURITY.md) · [English](SECURITY.en.md)

`Infra` publishes the container images that the other repositories of the organization depend on, so a flaw here reaches all of them.

## 1. Supported versions

Only `main` receives fixes. The `ghcr.io/insper-riscv/*:latest` images are rebuilt from it.

## 2. How to report a vulnerability

Do not open a public issue. Use the private reporting of GitHub, under **Security → Report a vulnerability** in this repository. Describe what was found, how to reproduce it and the impact you see; do not include real secrets in the report.

## 3. What to expect

1. The maintainer confirms receipt.
2. The impact is assessed and the fix lands on `main`.
3. The problem is disclosed after the fixed image is published.

## 4. Scope

| In scope | Out of scope |
| :--- | :--- |
| Recipes in `docker/` and the published images | Vulnerabilities of upstream tools unrelated to how we package them (report to the source project) |
| Workflows, actions and scripts of the repository | Attacks that need write access already granted to the repository |
| Supply chain of the images | |

---

Copyright 2026 Insper. Licensed under the [Apache License, Version 2.0](LICENSE).
